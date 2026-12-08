class_name DystopianZoneBuilder
extends Node3D
## MultiMesh-batched, zero-float trackside prop & pooled-VFX builder across 3 environmental zones:
##   - Zone A (0.00..0.34): Industrial City — pipe racks, junction boxes, conduit gantries, beacons
##   - Zone B (0.34..0.67): Scrap District — cantilevered scrap aprons, grounded junk platforms,
##     vehicle hulls, broken mech husks, scrap piles, rusted containers, damaged machinery, shanty pods
##   - Zone C (0.67..1.00): Battle District — collapsed shoulder aprons, exposed steel trusses,
##     mech/vehicle wreckage, ruined combat turrets, blast shields, scorched barricades
## Includes zero-allocation pre-allocated MultiMeshInstance3D object pools for Zone B/C sparks, smoke, and embers.

const GROUND_Y: float = -20.0
const MIN_LATERAL: float = 9.6
const AVOID_HALF_WIN: float = 0.0165
const AVOID_FRACS: Array[float] = [
	0.048, 0.062, 0.082, 0.135, 0.205, 0.282, 0.350,
	0.425, 0.562, 0.625, 0.660, 0.725, 0.905, 0.985,
]

const SHADER_BILLBOARD: Shader = preload("res://shaders/npr/npr_animated_billboard.gdshader")
const SHADER_HOLO: Shader = preload("res://shaders/npr/npr_hologram.gdshader")

@export var spline_path: NodePath = NodePath("../TrackSpline")
@export var road_width: float = 16.5

var _spline: TrackSpline = null
var _mobile_balanced: bool = false
var _placed_clusters: Array[Dictionary] = []

# Static MultiMesh tracking for quality scaling
# Each entry: {"mmi": MultiMeshInstance3D, "full_count": int, "mobile_ratio": float, "desktop_range": float, "mobile_range": float}
var _static_batches: Array[Dictionary] = []

# Pre-allocated VFX pools (zero per-frame allocations)
var _sparks_mmi: MultiMeshInstance3D = null
var _smoke_mmi: MultiMeshInstance3D = null
var _embers_mmi: MultiMeshInstance3D = null
var _visors_mmi: MultiMeshInstance3D = null

# 3 Multi-Material Pedestrian Archetype Pools (0 = Mechanic, 1 = Scavenger, 2 = Vendor)
var _ped_cloth_mmi: Array[MultiMeshInstance3D] = [null, null, null]
var _ped_metal_mmi: Array[MultiMeshInstance3D] = [null, null, null]
var _ped_accent_mmi: Array[MultiMeshInstance3D] = [null, null, null]

const SPARK_POOL_SIZE: int = 180
const SMOKE_POOL_SIZE: int = 120
const EMBER_POOL_SIZE: int = 140
const PED_ARCH_MAX: int = 12
const VISOR_POOL_MAX: int = 24

var _spark_active_count: int = SPARK_POOL_SIZE
var _smoke_active_count: int = SMOKE_POOL_SIZE
var _ember_active_count: int = EMBER_POOL_SIZE
var _ped_arch_counts: PackedInt32Array = PackedInt32Array([0, 0, 0])
var _ped_arch_active: PackedInt32Array = PackedInt32Array([0, 0, 0])
var _visor_count: int = 0
var _visor_active_count: int = 0
var _vfx_frame_idx: int = 0

# Emitter anchor arrays (populated once at build time)
var _spark_emitters: PackedVector3Array = PackedVector3Array()
var _spark_emitter_zone_c: PackedByteArray = PackedByteArray()
var _smoke_emitters: PackedVector3Array = PackedVector3Array()
var _smoke_emitter_zone_c: PackedByteArray = PackedByteArray()
var _ember_emitters: PackedVector3Array = PackedVector3Array()
var _ember_emitter_zone_c: PackedByteArray = PackedByteArray()

# Sparks pool state (Packed arrays => zero heap allocs in _process)
var _spark_pos: PackedVector3Array = PackedVector3Array()
var _spark_vel: PackedVector3Array = PackedVector3Array()
var _spark_life: PackedFloat32Array = PackedFloat32Array()
var _spark_max_life: PackedFloat32Array = PackedFloat32Array()
var _spark_col: PackedColorArray = PackedColorArray()
var _spark_emitter_idx: PackedInt32Array = PackedInt32Array()
var _spark_rng_state: int = 1337901

# Smoke pool state
var _smoke_base: PackedVector3Array = PackedVector3Array()
var _smoke_drift: PackedVector3Array = PackedVector3Array()
var _smoke_phase: PackedFloat32Array = PackedFloat32Array()
var _smoke_speed: PackedFloat32Array = PackedFloat32Array()
var _smoke_max_h: PackedFloat32Array = PackedFloat32Array()
var _smoke_scale: PackedFloat32Array = PackedFloat32Array()
var _smoke_col: PackedColorArray = PackedColorArray()

# Embers pool state
var _ember_base: PackedVector3Array = PackedVector3Array()
var _ember_swirl: PackedVector3Array = PackedVector3Array()
var _ember_phase: PackedFloat32Array = PackedFloat32Array()
var _ember_speed: PackedFloat32Array = PackedFloat32Array()
var _ember_max_h: PackedFloat32Array = PackedFloat32Array()
var _ember_size: PackedFloat32Array = PackedFloat32Array()
var _ember_col: PackedColorArray = PackedColorArray()
var _vfx_time: float = 0.0

# Showcase Pedestrian & Flickering Visor pool state (zero heap allocs in _process)
var _ped_arch: PackedInt32Array = PackedInt32Array()
var _ped_slot: PackedInt32Array = PackedInt32Array()
var _ped_pos_a: PackedVector3Array = PackedVector3Array()
var _ped_pos_b: PackedVector3Array = PackedVector3Array()
var _ped_phase: PackedFloat32Array = PackedFloat32Array()
var _ped_speed: PackedFloat32Array = PackedFloat32Array()
var _ped_scale: PackedFloat32Array = PackedFloat32Array()
var _ped_yaw_idle: PackedFloat32Array = PackedFloat32Array()

var _visor_xforms: Array[Transform3D] = []
var _visor_base_col: PackedColorArray = PackedColorArray()
var _visor_freq: PackedFloat32Array = PackedFloat32Array()
var _visor_phase: PackedFloat32Array = PackedFloat32Array()

# Shared NPR & separated physical materials
var _mat_deck_matte: Material
var _mat_concrete_caisson: Material
var _mat_ind_steel: Material
var _mat_ind_trim: Material
var _mat_scrap_rust: Material
var _mat_scrap_teal: Material
var _mat_scrap_metal: Material
var _mat_bare_steel: Material
var _mat_shanty_metal: Material
var _mat_shop_interior: Material
var _mat_fabric_awning: Material
var _mat_rubber_tire: Material
var _mat_cracked_glass: Material
var _mat_dark_iron: Material
var _mat_cyborg_alloy: Material
var _mat_ped_cloth: Array[Material] = []
var _mat_ped_metal: Material
var _mat_ped_accent: Material
var _mat_battle_charcoal: Material
var _mat_battle_truss: Material
var _mat_unshaded_lights: StandardMaterial3D
var _mat_holo_ad_a: ShaderMaterial
var _mat_holo_ad_b: ShaderMaterial
var _mat_holo_strip: ShaderMaterial
var _showcase_cables_mi: MeshInstance3D = null
var _showcase_collider_body: StaticBody3D = null


func _ready() -> void:
	_spline = get_node_or_null(spline_path) as TrackSpline
	if _spline == null and get_parent() != null:
		_spline = get_parent().get_node_or_null("TrackSpline") as TrackSpline
	if _spline == null:
		_spline = TrackSpline.new()

	_init_materials()
	_build_all_zones()
	_init_pooled_vfx()


func set_quality_mobile_balanced(mobile_balanced: bool) -> void:
	_mobile_balanced = mobile_balanced
	for entry: Dictionary in _static_batches:
		var mmi: MultiMeshInstance3D = entry["mmi"]
		if mmi == null or mmi.multimesh == null:
			continue
		var full_count: int = int(entry["full_count"])
		var ratio: float = float(entry["mobile_ratio"])
		if ratio < 0.999:
			mmi.multimesh.visible_instance_count = maxi(1, int(round(float(full_count) * ratio))) if mobile_balanced else full_count
		else:
			mmi.multimesh.visible_instance_count = full_count
		mmi.visibility_range_end = float(entry["mobile_range"]) if mobile_balanced else float(entry["desktop_range"])

	_spark_active_count = 90 if mobile_balanced else SPARK_POOL_SIZE
	_smoke_active_count = 60 if mobile_balanced else SMOKE_POOL_SIZE
	_ember_active_count = 70 if mobile_balanced else EMBER_POOL_SIZE
	for a in range(3):
		var full_c: int = _ped_arch_counts[a]
		_ped_arch_active[a] = mini(full_c, 6) if mobile_balanced else full_c
		for mmi: MultiMeshInstance3D in [_ped_cloth_mmi[a], _ped_metal_mmi[a], _ped_accent_mmi[a]]:
			if mmi != null and mmi.multimesh != null:
				mmi.multimesh.visible_instance_count = _ped_arch_active[a]
				mmi.visibility_range_end = 140.0 if mobile_balanced else 200.0
	_visor_active_count = mini(_visor_count, 10) if mobile_balanced else _visor_count

	if _sparks_mmi != null and _sparks_mmi.multimesh != null:
		_sparks_mmi.multimesh.visible_instance_count = _spark_active_count
		_sparks_mmi.visibility_range_end = 155.0 if mobile_balanced else 220.0
	if _smoke_mmi != null and _smoke_mmi.multimesh != null:
		_smoke_mmi.multimesh.visible_instance_count = _smoke_active_count
		_smoke_mmi.visibility_range_end = 175.0 if mobile_balanced else 260.0
	if _embers_mmi != null and _embers_mmi.multimesh != null:
		_embers_mmi.multimesh.visible_instance_count = _ember_active_count
		_embers_mmi.visibility_range_end = 165.0 if mobile_balanced else 235.0
	if _visors_mmi != null and _visors_mmi.multimesh != null:
		_visors_mmi.multimesh.visible_instance_count = _visor_active_count
		_visors_mmi.visibility_range_end = 140.0 if mobile_balanced else 200.0
	if _showcase_cables_mi != null:
		_showcase_cables_mi.visibility_range_end = 175.0 if mobile_balanced else 255.0


func _process(delta: float) -> void:
	var dt: float = minf(delta, 0.05)
	if dt <= 0.0:
		return
	_vfx_time += dt
	_vfx_frame_idx += 1
	_update_sparks_pool(dt)
	_update_embers_pool(dt)
	_update_pedestrians_pool(dt)
	# Smoke & cyborg visor flickers update at half-rate (zero visual loss, 50% fewer buffer writes)
	if (_vfx_frame_idx & 1) == 0:
		_update_smoke_pool(dt * 2.0)
		_update_cyborg_visors_pool()


func _init_materials() -> void:
	var deck_std := StandardMaterial3D.new()
	deck_std.albedo_color = Color(0.08, 0.08, 0.10)
	deck_std.metallic = 0.20
	deck_std.roughness = 0.90
	_mat_deck_matte = deck_std

	var caisson_std := StandardMaterial3D.new()
	caisson_std.albedo_color = Color(0.14, 0.14, 0.16)
	caisson_std.metallic = 0.05
	caisson_std.roughness = 0.92
	_mat_concrete_caisson = caisson_std

	var tire_std := StandardMaterial3D.new()
	tire_std.albedo_color = Color(0.05, 0.05, 0.06)
	tire_std.metallic = 0.02
	tire_std.roughness = 0.92
	_mat_rubber_tire = tire_std

	var glass_std := StandardMaterial3D.new()
	glass_std.albedo_color = Color(0.28, 0.42, 0.45, 0.56)
	glass_std.metallic = 0.15
	glass_std.roughness = 0.32
	glass_std.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mat_cracked_glass = glass_std

	_mat_ind_steel = HumanoidMeshBuilder.make_npr_material(
		Color(0.12, 0.14, 0.21), Color(0.16, 0.90, 1.0), 0.45, 0.62, Color.BLACK, 0.0, 0.14
	)
	_mat_ind_trim = HumanoidMeshBuilder.make_npr_material(
		Color(0.16, 0.18, 0.26), Color(1.0, 0.60, 0.22), 0.42, 0.58, Color(0.08, 0.38, 0.48), 0.22, 0.12
	)
	_mat_scrap_rust = _make_matte_npr_mat(
		Color(0.38, 0.20, 0.12), Color(0.75, 0.42, 0.16), 0.18, 0.86, Color.BLACK, 0.0, 0.14, 0.10
	)
	_mat_scrap_teal = _make_matte_npr_mat(
		Color(0.24, 0.34, 0.36), Color(0.65, 0.44, 0.20), 0.20, 0.82, Color.BLACK, 0.0, 0.14, 0.10
	)
	_mat_scrap_metal = _make_matte_npr_mat(
		Color(0.24, 0.25, 0.28), Color(0.62, 0.42, 0.20), 0.26, 0.84, Color.BLACK, 0.0, 0.16, 0.10
	)
	_mat_bare_steel = _make_matte_npr_mat(
		Color(0.34, 0.36, 0.40), Color(0.80, 0.62, 0.34), 0.72, 0.42, Color.BLACK, 0.0, 0.14, 0.12
	)
	_mat_shanty_metal = _make_matte_npr_mat(
		Color(0.28, 0.22, 0.19), Color(0.82, 0.54, 0.22), 0.18, 0.84, Color(0.18, 0.09, 0.02), 0.08, 0.16, 0.08
	)
	_mat_shop_interior = _make_matte_npr_mat(
		Color(0.30, 0.26, 0.22), Color(0.85, 0.58, 0.28), 0.20, 0.84, Color(0.36, 0.22, 0.08), 0.22, 0.16, 0.08
	)
	_mat_fabric_awning = _make_matte_npr_mat(
		Color(0.36, 0.16, 0.12), Color(0.65, 0.40, 0.24), 0.0, 0.94, Color.BLACK, 0.0, 0.06, 0.05
	)
	_mat_dark_iron = _make_matte_npr_mat(
		Color(0.11, 0.11, 0.13), Color(0.55, 0.36, 0.18), 0.22, 0.88, Color.BLACK, 0.0, 0.14, 0.08
	)
	_mat_cyborg_alloy = _make_matte_npr_mat(
		Color(0.28, 0.30, 0.36), Color(0.75, 0.50, 0.22), 0.34, 0.75, Color.BLACK, 0.0, 0.16, 0.12
	)
	_mat_ped_cloth = [
		_make_matte_npr_mat(Color(0.38, 0.22, 0.13), Color(0.82, 0.54, 0.24), 0.0, 0.88, Color.BLACK, 0.0, 0.08, 0.08),
		_make_matte_npr_mat(Color(0.22, 0.27, 0.23), Color(0.65, 0.55, 0.30), 0.0, 0.90, Color.BLACK, 0.0, 0.08, 0.08),
		_make_matte_npr_mat(Color(0.18, 0.20, 0.28), Color(0.72, 0.52, 0.26), 0.08, 0.84, Color.BLACK, 0.0, 0.10, 0.10),
	]
	_mat_ped_metal = _make_matte_npr_mat(
		Color(0.34, 0.36, 0.42), Color(0.85, 0.56, 0.26), 0.75, 0.40, Color.BLACK, 0.0, 0.16, 0.14
	)
	var acc_std := StandardMaterial3D.new()
	acc_std.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	acc_std.vertex_color_use_as_albedo = true
	_mat_ped_accent = acc_std
	_mat_battle_charcoal = HumanoidMeshBuilder.make_npr_material(
		Color(0.08, 0.07, 0.10), Color(1.0, 0.38, 0.14), 0.25, 0.86, Color.BLACK, 0.0, 0.16
	)
	_mat_battle_truss = HumanoidMeshBuilder.make_npr_material(
		Color(0.16, 0.13, 0.15), Color(1.0, 0.46, 0.16), 0.48, 0.66, Color.BLACK, 0.0, 0.14
	)

	_mat_unshaded_lights = StandardMaterial3D.new()
	_mat_unshaded_lights.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mat_unshaded_lights.vertex_color_use_as_albedo = true

	_mat_holo_ad_a = _make_aged_billboard_mat(
		"res://assets/textures/billboards/holo_cyborg_ad.jpg",
		Color(0.58, 0.48, 0.42, 1.0),
		Color(0.84, 0.44, 0.14, 1.0),
		0.86
	)
	_mat_holo_ad_b = _make_aged_billboard_mat(
		"res://assets/textures/billboards/cyber_rift_neon.jpg",
		Color(0.46, 0.56, 0.54, 1.0),
		Color(0.22, 0.64, 0.60, 1.0),
		0.82
	)
	_mat_holo_strip = ShaderMaterial.new()
	_mat_holo_strip.shader = SHADER_HOLO
	_mat_holo_strip.set_shader_parameter("holo_color", Color(0.95, 0.54, 0.16, 1.0))
	_mat_holo_strip.set_shader_parameter("alpha_base", 0.28)
	_mat_holo_strip.set_shader_parameter("scanline_density", 40.0)
	_mat_holo_strip.set_shader_parameter("scroll_speed", 3.4)
	_mat_holo_strip.set_shader_parameter("emission_boost", 1.20)


func _make_aged_billboard_mat(tex_path: String, tint: Color, border_col: Color, bright: float) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = SHADER_BILLBOARD
	m.set_shader_parameter("tint_color", tint)
	m.set_shader_parameter("border_neon", border_col)
	m.set_shader_parameter("brightness", bright)
	if ResourceLoader.exists(tex_path):
		var tex := load(tex_path) as Texture2D
		if tex != null:
			m.set_shader_parameter("billboard_tex", tex)
			m.set_shader_parameter("use_texture", 1.0)
			return m
	m.set_shader_parameter("use_texture", 0.0)
	return m


func _make_matte_npr_mat(
	albedo: Color,
	rim: Color,
	metallic: float,
	roughness: float,
	emission: Color,
	emission_strength: float,
	panel_strength: float,
	rim_strength: float
) -> ShaderMaterial:
	var m := HumanoidMeshBuilder.make_npr_material(
		albedo, rim, metallic, roughness, emission, emission_strength, panel_strength
	)
	m.set_shader_parameter("rim_strength", rim_strength)
	m.set_shader_parameter("cel_softness", 0.12)
	return m


func _build_all_zones() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 9042

	_build_zone_a_industrial(rng)
	_build_zone_b_scrap_district(rng)
	_build_scrap_showcase(rng)
	_build_zone_c_battle_district(rng)


# ==============================================================================
# ZONE A: INDUSTRIAL CITY (frac 0.00 .. 0.34)
# ==============================================================================

func _build_zone_a_industrial(rng: RandomNumberGenerator) -> void:
	var x_aprons: Array[Transform3D] = []
	var x_struts: Array[Transform3D] = []
	var x_pipes: Array[Transform3D] = []
	var x_jboxes: Array[Transform3D] = []
	var x_gantries: Array[Transform3D] = []
	var x_lights: Array[Transform3D] = []
	var c_lights: Array[Color] = []

	var samples: int = 38
	for i in range(samples):
		var frac: float = lerpf(0.016, 0.332, float(i) / float(samples - 1))
		if not _is_frac_clear(frac):
			continue
		var f: Dictionary = _spline.sample_track(frac * _spline.loop_length)
		var pos: Vector3 = f["pos"]
		var right: Vector3 = _flat_right(f)

		var side: float = -1.0 if (i % 2 == 0) else 1.0
		# Place occasional opposite-side companion on straight stretches
		var sides_to_try: Array[float] = [side]
		if i % 3 == 0:
			sides_to_try.append(-side)

		for s_val: float in sides_to_try:
			var apron_lat: float = 12.75
			var world_center: Vector3 = pos + right * (s_val * apron_lat)
			if not _is_spot_clear(world_center, 3.0, false, pos.y + 8.0):
				continue

			var basis: Basis = _outward_basis(right, s_val)
			var apron_y: float = pos.y - 0.32
			var surface_y: float = apron_y + 0.25

			if not _is_extent_frac_clear(world_center, basis.z, 3.6):
				continue

			# Conduit gantry check BEFORE registering cluster so it doesn't collide with itself
			var gantry_pt: Vector3 = pos + right * (s_val * 14.3)
			if i % 2 == 0 and _is_spot_clear(gantry_pt, 1.4, true, pos.y + 8.5):
				x_gantries.append(Transform3D(basis, Vector3(gantry_pt.x, surface_y - 0.04, gantry_pt.z)))
				var beacon_pt: Vector3 = gantry_pt - (right * s_val) * 3.1
				x_lights.append(Transform3D(basis.scaled(Vector3(0.35, 0.25, 0.95)), Vector3(beacon_pt.x, surface_y + 6.45, beacon_pt.z)))
				c_lights.append(Color(0.16, 0.94, 1.0) * 1.7)

			_register_cluster(world_center, 3.0)

			# Structural apron + under-deck strut bolting to highway underside
			x_aprons.append(Transform3D(basis, Vector3(world_center.x, apron_y, world_center.z)))
			var strut_pt: Vector3 = pos + right * (s_val * 11.4)
			x_struts.append(Transform3D(basis, Vector3(strut_pt.x, pos.y - 0.55, strut_pt.z)))

			# Heavy industrial pipe rack running along the apron
			var pipe_pt: Vector3 = pos + right * (s_val * 13.8)
			x_pipes.append(Transform3D(basis, Vector3(pipe_pt.x, surface_y - 0.04, pipe_pt.z)))

			# High-voltage junction boxes seated on inner/mid apron
			var jbox_pt: Vector3 = pos + right * (s_val * 11.0)
			x_jboxes.append(Transform3D(basis, Vector3(jbox_pt.x, surface_y - 0.04, jbox_pt.z)))
			# Cyan/amber junction indicator strip
			x_lights.append(Transform3D(basis.scaled(Vector3(0.45, 0.22, 1.3)), Vector3(jbox_pt.x, surface_y + 1.55, jbox_pt.z)))
			c_lights.append(Color(0.18, 0.96, 1.0) * 1.6 if (i % 2 == 0) else Color(1.0, 0.62, 0.16) * 1.5)

	# Note: aprons & struts share ratio=1.0 so props never lose their support on mobile
	_add_static_batch("ZoneA_Aprons", _create_apron_mesh(5.8, 0.50, 9.6), _mat_deck_matte, x_aprons, 1.0, 290.0, 210.0)
	_add_static_batch("ZoneA_Struts", _create_cantilever_strut_mesh(), _mat_ind_steel, x_struts, 1.0, 280.0, 200.0)
	_add_static_batch("ZoneA_PipeRacks", _create_pipe_rack_mesh(), _mat_ind_trim, x_pipes, 0.72, 260.0, 190.0)
	_add_static_batch("ZoneA_JunctionBoxes", _create_junction_box_mesh(), _mat_ind_steel, x_jboxes, 0.65, 240.0, 180.0)
	_add_static_batch("ZoneA_ConduitGantries", _create_conduit_gantry_mesh(), _mat_ind_trim, x_gantries, 0.75, 290.0, 210.0)
	_add_static_color_batch("ZoneA_BeaconLights", _create_box_beacon_mesh(), _mat_unshaded_lights, x_lights, c_lights, 0.65, 270.0, 190.0)


# ==============================================================================
# ZONE B: SCRAP DISTRICT (frac 0.34 .. 0.67)
# ==============================================================================

func _build_zone_b_scrap_district(rng: RandomNumberGenerator) -> void:
	var x_aprons: Array[Transform3D] = []
	var x_struts: Array[Transform3D] = []
	var x_platforms: Array[Transform3D] = []
	var x_pylons: Array[Transform3D] = []
	var x_footings: Array[Transform3D] = []

	var x_containers: Array[Transform3D] = []
	var x_vehicles: Array[Transform3D] = []
	var x_mechs: Array[Transform3D] = []
	var x_scrap_piles: Array[Transform3D] = []
	var x_machinery: Array[Transform3D] = []
	var x_shanties: Array[Transform3D] = []
	var x_shanty_lights: Array[Transform3D] = []
	var c_shanty_lights: Array[Color] = []

	var plat_variant: int = 0
	var apron_variant: int = 0
	var samples: int = 24
	for i in range(samples):
		var frac: float = lerpf(0.358, 0.652, float(i) / float(samples - 1))
		# Leave 0.42..0.56 to the dedicated Milestone 2A Scrap District Showcase
		if frac >= 0.42 and frac <= 0.56:
			continue
		if not _is_frac_clear(frac):
			continue
		var f: Dictionary = _spline.sample_track(frac * _spline.loop_length)
		var pos: Vector3 = f["pos"]
		var right: Vector3 = _flat_right(f)

		for side_idx in range(2):
			var s_val: float = -1.0 if side_idx == 0 else 1.0
			# Keep wall-run side slightly clearer right beside panels while still flanking
			var near_wall_right: bool = (frac >= 0.428 and frac <= 0.468 and s_val > 0.0)
			var near_wall_left: bool = (frac >= 0.488 and frac <= 0.528 and s_val < 0.0)
			if (near_wall_right or near_wall_left) and (i % 2 == 1):
				continue

			var use_grounded_platform: bool = ((i + side_idx) % 2 == 0)
			var basis: Basis = _outward_basis(right, s_val)
			var along: Vector3 = basis.z

			if use_grounded_platform:
				# Grounded junk platform anchored to GROUND_Y = -20.0 via twin pylons + footings
				var plat_lat: float = 15.2 if (near_wall_right or near_wall_left) else rng.randf_range(14.2, 16.2)
				var plat_center: Vector3 = pos + right * (s_val * plat_lat)
				if not _is_spot_clear(plat_center, 4.2, false, pos.y + 6.0):
					continue
				if not _is_extent_frac_clear(plat_center, along, 4.0):
					continue
				_register_cluster(plat_center, 3.8)

				var plat_y: float = pos.y - rng.randf_range(0.25, 0.95)
				var surface_y: float = plat_y + 0.35
				x_platforms.append(Transform3D(basis, Vector3(plat_center.x, plat_y, plat_center.z)))
				_append_grounded_pylons(plat_center, plat_y - 0.25, basis, 2.5, x_pylons, x_footings)

				# Populate grounded platform with dense salvage props
				var roll: int = plat_variant % 4
				plat_variant += 1
				if roll == 0:
					# Stacked rusted cargo containers + scrap pile
					var c1_pos: Vector3 = plat_center + along * 1.4 + (right * s_val) * 0.8
					var c1_basis: Basis = basis.rotated(Vector3.UP, rng.randf_range(-0.18, 0.18))
					x_containers.append(Transform3D(c1_basis, Vector3(c1_pos.x, surface_y - 0.05, c1_pos.z)))
					if plat_variant % 2 == 0:
						var c2_basis: Basis = c1_basis.rotated(Vector3.UP, rng.randf_range(-0.14, 0.14))
						x_containers.append(Transform3D(c2_basis, Vector3(c1_pos.x, surface_y + 2.30, c1_pos.z)))
					var pile_pos: Vector3 = plat_center - along * 2.5 - (right * s_val) * 1.2
					x_scrap_piles.append(Transform3D(basis.rotated(Vector3.UP, rng.randf_range(0.0, TAU)), Vector3(pile_pos.x, surface_y - 0.05, pile_pos.z)))
					_add_smoke_emitter(Vector3(pile_pos.x, surface_y + 1.2, pile_pos.z), false)
				elif roll == 1:
					# Cyborg settlement shanty pod with warm/amber glowing windows & lantern + broken mech husk
					var sh_pos: Vector3 = plat_center + (right * s_val) * 0.9 - along * 0.8
					var sh_basis: Basis = basis.rotated(Vector3.UP, rng.randf_range(-0.20, 0.20))
					x_shanties.append(Transform3D(sh_basis, Vector3(sh_pos.x, surface_y - 0.05, sh_pos.z)))
					var win_pos: Vector3 = sh_pos - sh_basis.x * 1.68 + Vector3(0.0, 1.35, 0.0)
					x_shanty_lights.append(Transform3D(sh_basis.scaled(Vector3(0.18, 0.55, 1.45)), win_pos))
					c_shanty_lights.append(Color(1.0, 0.64, 0.18) * 1.85)
					var lantern_pos: Vector3 = sh_pos - sh_basis.x * 2.15 + Vector3(0.0, 2.15, 1.2)
					x_shanty_lights.append(Transform3D(sh_basis.scaled(Vector3(0.32, 0.32, 0.32)), lantern_pos))
					c_shanty_lights.append(Color(1.0, 0.52, 0.12) * 2.1)

					var mh_pos: Vector3 = plat_center + along * 2.8 - (right * s_val) * 1.6
					x_mechs.append(Transform3D(basis.rotated(Vector3.UP, rng.randf_range(-0.5, 0.5)), Vector3(mh_pos.x, surface_y - 0.05, mh_pos.z)))
					_add_spark_emitter(Vector3(mh_pos.x, surface_y + 1.1, mh_pos.z), false)
					_add_ember_emitter(Vector3(sh_pos.x, surface_y + 0.6, sh_pos.z) - sh_basis.x * 2.4, false)
				elif roll == 2:
					# Abandoned vehicle hull + damaged machinery
					var vh_pos: Vector3 = plat_center - along * 1.2 - (right * s_val) * 1.0
					var vh_basis: Basis = basis.rotated(Vector3.UP, rng.randf_range(-0.45, 0.45))
					x_vehicles.append(Transform3D(vh_basis, Vector3(vh_pos.x, surface_y - 0.05, vh_pos.z)))
					var dm_pos: Vector3 = plat_center + along * 2.4 + (right * s_val) * 1.1
					x_machinery.append(Transform3D(basis.rotated(Vector3.UP, rng.randf_range(-0.3, 0.3)), Vector3(dm_pos.x, surface_y - 0.05, dm_pos.z)))
					_add_smoke_emitter(Vector3(dm_pos.x, surface_y + 1.8, dm_pos.z), false)
					_add_spark_emitter(Vector3(dm_pos.x, surface_y + 1.1, dm_pos.z), false)
				else:
					# Salvage shanty + scrap pile + vehicle hull
					var sh_pos2: Vector3 = plat_center + along * 1.6 + (right * s_val) * 1.0
					var sh_b2: Basis = basis.rotated(Vector3.UP, rng.randf_range(-0.22, 0.22))
					x_shanties.append(Transform3D(sh_b2, Vector3(sh_pos2.x, surface_y - 0.05, sh_pos2.z)))
					x_shanty_lights.append(Transform3D(sh_b2.scaled(Vector3(0.18, 0.55, 1.45)), sh_pos2 - sh_b2.x * 1.68 + Vector3(0.0, 1.35, 0.0)))
					c_shanty_lights.append(Color(1.0, 0.68, 0.22) * 1.8)
					var vh_pos2: Vector3 = plat_center - along * 2.2 - (right * s_val) * 1.2
					x_vehicles.append(Transform3D(basis.rotated(Vector3.UP, rng.randf_range(-0.4, 0.4)), Vector3(vh_pos2.x, surface_y - 0.05, vh_pos2.z)))
					_add_ember_emitter(Vector3(vh_pos2.x, surface_y + 0.7, vh_pos2.z), false)
			else:
				# Cantilevered scrap-yard apron bolted to highway underside
				var apron_lat: float = 12.75
				var apron_center: Vector3 = pos + right * (s_val * apron_lat)
				if not _is_spot_clear(apron_center, 2.8, false, pos.y + 5.0):
					continue
				if not _is_extent_frac_clear(apron_center, along, 3.4):
					continue
				_register_cluster(apron_center, 2.9)

				var apron_y: float = pos.y - 0.32
				var surface_y: float = apron_y + 0.25
				x_aprons.append(Transform3D(basis, Vector3(apron_center.x, apron_y, apron_center.z)))
				var strut_pt: Vector3 = pos + right * (s_val * 11.4)
				x_struts.append(Transform3D(basis, Vector3(strut_pt.x, pos.y - 0.55, strut_pt.z)))

				var sub_roll: int = apron_variant % 3
				apron_variant += 1
				if sub_roll == 0:
					# Broken mech husk + scrap pile on apron
					var mh_p: Vector3 = apron_center - along * 1.4
					x_mechs.append(Transform3D(basis.rotated(Vector3.UP, rng.randf_range(-0.6, 0.6)), Vector3(mh_p.x, surface_y - 0.04, mh_p.z)))
					var sp_p: Vector3 = apron_center + along * 2.0
					x_scrap_piles.append(Transform3D(basis.rotated(Vector3.UP, rng.randf_range(0.0, TAU)), Vector3(sp_p.x, surface_y - 0.04, sp_p.z)))
					_add_spark_emitter(Vector3(mh_p.x, surface_y + 1.0, mh_p.z), false)
				elif sub_roll == 1:
					# Rusted container + shanty lantern
					var ct_p: Vector3 = apron_center - along * 1.2 + (right * s_val) * 0.5
					x_containers.append(Transform3D(basis.rotated(Vector3.UP, rng.randf_range(-0.15, 0.15)), Vector3(ct_p.x, surface_y - 0.04, ct_p.z)))
					_add_ember_emitter(Vector3(ct_p.x, surface_y + 0.8, ct_p.z), false)
				else:
					# Damaged machinery + abandoned vehicle hull
					var dm_p: Vector3 = apron_center + along * 1.4
					x_machinery.append(Transform3D(basis.rotated(Vector3.UP, rng.randf_range(-0.35, 0.35)), Vector3(dm_p.x, surface_y - 0.04, dm_p.z)))
					var vh_p: Vector3 = apron_center - along * 2.0 - (right * s_val) * 0.4
					x_vehicles.append(Transform3D(basis.rotated(Vector3.UP, rng.randf_range(-0.5, 0.5)), Vector3(vh_p.x, surface_y - 0.04, vh_p.z)))
					_add_smoke_emitter(Vector3(dm_p.x, surface_y + 1.5, dm_p.z), false)

	_add_static_batch("ZoneB_ScrapAprons", _create_apron_mesh(5.8, 0.50, 9.6), _mat_deck_matte, x_aprons, 1.0, 290.0, 210.0)
	_add_static_batch("ZoneB_ApronStruts", _create_cantilever_strut_mesh(), _mat_scrap_metal, x_struts, 1.0, 280.0, 200.0)
	_add_static_batch("ZoneB_JunkPlatforms", _create_apron_mesh(8.8, 0.70, 11.4), _mat_deck_matte, x_platforms, 1.0, 310.0, 220.0)
	_add_static_batch("ZoneB_PlatformPylons", ProceduralMeshLib.create_chamfered_deck(1.25, 1.0, 1.25, 0.20), _mat_scrap_metal, x_pylons, 1.0, 310.0, 220.0)
	_add_static_batch("ZoneB_PlatformFootings", ProceduralMeshLib.create_chamfered_deck(2.8, 1.2, 2.8, 0.25), _mat_scrap_metal, x_footings, 1.0, 310.0, 220.0)

	_add_static_batch("ZoneB_RustContainers", _create_rusted_container_mesh(), _mat_scrap_rust, x_containers, 0.75, 280.0, 200.0)
	_add_static_batch("ZoneB_VehicleHulls", _create_vehicle_hull_mesh(), _mat_scrap_teal, x_vehicles, 0.68, 250.0, 185.0)
	_add_static_batch("ZoneB_MechHusks", _create_mech_husk_mesh(), _mat_ind_steel, x_mechs, 0.68, 245.0, 185.0)
	_add_static_batch("ZoneB_ScrapPiles", _create_scrap_pile_mesh(), _mat_scrap_metal, x_scrap_piles, 0.65, 235.0, 180.0)
	_add_static_batch("ZoneB_DamagedMachinery", _create_damaged_machinery_mesh(), _mat_scrap_rust, x_machinery, 0.70, 255.0, 190.0)
	_add_static_batch("ZoneB_ShantyPods", _create_shanty_pod_mesh(), _mat_shanty_metal, x_shanties, 0.80, 275.0, 195.0)
	_add_static_color_batch("ZoneB_ShantyLights", _create_box_beacon_mesh(), _mat_unshaded_lights, x_shanty_lights, c_shanty_lights, 0.80, 285.0, 200.0)


# ==============================================================================
# MILESTONE 2A: SCRAP DISTRICT SHOWCASE (frac 0.42 .. 0.56, ~100m market hub)
# ==============================================================================

func _build_scrap_showcase(rng: RandomNumberGenerator) -> void:
	var x_decks: Array[Transform3D] = []
	var x_curbs: Array[Transform3D] = []
	var x_struts: Array[Transform3D] = []
	var x_truss_piers: Array[Transform3D] = []
	var x_caissons: Array[Transform3D] = []
	var x_knee_braces: Array[Transform3D] = []
	var x_gangways: Array[Transform3D] = []
	var x_stairs: Array[Transform3D] = []
	var x_mezz_decks: Array[Transform3D] = []
	var x_mezz_posts: Array[Transform3D] = []

	var x_coupe_chassis: Array[Transform3D] = []
	var x_coupe_tires: Array[Transform3D] = []
	var x_coupe_engines: Array[Transform3D] = []
	var x_coupe_glass: Array[Transform3D] = []
	var x_truck_chassis: Array[Transform3D] = []
	var x_truck_tires: Array[Transform3D] = []
	var x_truck_engines: Array[Transform3D] = []
	var x_truck_glass: Array[Transform3D] = []

	var x_cyborg_torsos: Array[Transform3D] = []
	var x_robot_limbs: Array[Transform3D] = []

	# 3 distinct shop archetypes + separated fabric awnings + bare-steel hoists/tool racks
	var x_shop_garages: Array[Transform3D] = []
	var x_garage_roofs: Array[Transform3D] = []
	var x_shop_kiosks: Array[Transform3D] = []
	var x_kiosk_roofs: Array[Transform3D] = []
	var x_shop_shacks: Array[Transform3D] = []
	var x_shack_roofs: Array[Transform3D] = []
	var x_shop_interiors: Array[Transform3D] = []
	var x_shop_tools: Array[Transform3D] = []
	var x_fabric_awnings: Array[Transform3D] = []
	var x_market_lights: Array[Transform3D] = []
	var c_market_lights: Array[Color] = []

	var x_open_containers: Array[Transform3D] = []
	var x_pumps: Array[Transform3D] = []
	var x_scrap_heaps: Array[Transform3D] = []
	var x_utility_poles: Array[Transform3D] = []
	var x_overhead_pipes: Array[Transform3D] = []

	var x_slim_frames: Array[Transform3D] = []
	var x_holo_faces_a: Array[Transform3D] = []
	var x_holo_faces_b: Array[Transform3D] = []
	var x_holo_strips: Array[Transform3D] = []

	# Camera collision body (layer 1, mask 0) strictly outside |lateral| >= 9.6m
	_showcase_collider_body = StaticBody3D.new()
	_showcase_collider_body.name = "ShowcaseCameraColliders"
	_showcase_collider_body.collision_layer = 1
	_showcase_collider_body.collision_mask = 0
	add_child(_showcase_collider_body)

	var shape_deck := BoxShape3D.new(); shape_deck.size = Vector3(10.8, 0.72, 11.4)
	var shape_curb := BoxShape3D.new(); shape_curb.size = Vector3(1.5, 1.25, 12.2)
	var shape_shop := BoxShape3D.new(); shape_shop.size = Vector3(4.0, 3.6, 4.9)
	var shape_mezz := BoxShape3D.new(); shape_mezz.size = Vector3(5.0, 0.38, 8.6)
	var shape_pole := BoxShape3D.new(); shape_pole.size = Vector3(0.65, 5.2, 0.65)
	var shape_sign := BoxShape3D.new(); shape_sign.size = Vector3(2.8, 1.4, 0.35)
	var shape_cont := BoxShape3D.new(); shape_cont.size = Vector3(4.9, 2.45, 2.55)

	var cable_spans: Array[Dictionary] = []
	var prev_pole_top: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
	var prev_deck_link: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
	var prev_roof_pipe: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]

	var hub_fracs: Array[float] = [0.449, 0.471, 0.493, 0.516, 0.538]
	for h_idx in range(hub_fracs.size()):
		var frac: float = hub_fracs[h_idx]
		var f: Dictionary = _spline.sample_track(frac * _spline.loop_length)
		var pos: Vector3 = f["pos"]
		var fwd: Vector3 = Vector3(f["forward"].x, 0.0, f["forward"].z).normalized()
		if fwd.length_squared() < 0.001:
			fwd = Vector3.FORWARD
		var right: Vector3 = _flat_right(f)

		for side_idx in range(2):
			var s_val: float = -1.0 if side_idx == 0 else 1.0
			var basis: Basis = _outward_basis(right, s_val)
			var out_x: Vector3 = basis.x
			var along: Vector3 = basis.z

			var near_wall_panel: bool = (frac >= 0.440 and frac <= 0.468 and s_val > 0.0) or (frac >= 0.488 and frac <= 0.526 and s_val < 0.0)
			var deck_lat: float = 16.0 if near_wall_panel else 15.6
			var deck_center: Vector3 = pos + right * (s_val * deck_lat)
			if not _is_spot_clear(deck_center, 5.2, false, pos.y + 8.0):
				continue
			if not _is_extent_frac_clear(deck_center, along, 4.4):
				continue
			_register_cluster(deck_center, 4.8)

			var deck_y: float = pos.y - 0.30
			var surface_y: float = deck_y + 0.36
			var deck_xf := Transform3D(basis, Vector3(deck_center.x, deck_y, deck_center.z))
			x_decks.append(deck_xf)
			_add_showcase_collider(shape_deck, deck_xf)

			# Continuous concrete curb foundation bolted to highway underside (inner edge >= 9.65m)
			var curb_pt: Vector3 = pos + right * (s_val * 10.42)
			var curb_xf := Transform3D(basis, Vector3(curb_pt.x, pos.y - 0.56, curb_pt.z))
			x_curbs.append(curb_xf)
			_add_showcase_collider(shape_curb, curb_xf)

			# Heavy cross-braced steel truss piers embedded -0.8m into GROUND_Y = -20.0 + caisson footings + knee braces
			var ground_embed: float = GROUND_Y - 0.80
			var pier_top_y: float = deck_y - 0.28
			var pier_h: float = maxf(pier_top_y - ground_embed, 2.0)
			var pier_mid_y: float = (pier_top_y + ground_embed) * 0.5
			var pier_basis: Basis = basis.scaled(Vector3(1.0, pier_h, 1.0))
			for dz_p: float in [-3.1, 3.1]:
				var p_xz: Vector3 = deck_center + along * dz_p
				x_truss_piers.append(Transform3D(pier_basis, Vector3(p_xz.x, pier_mid_y, p_xz.z)))
				x_caissons.append(Transform3D(basis, Vector3(p_xz.x, GROUND_Y + 0.50, p_xz.z)))
				x_knee_braces.append(Transform3D(basis, Vector3(p_xz.x, pier_top_y - 1.35, p_xz.z)))

			# Under-deck bolted strut linking inner curb/deck edge to highway underside (y <= -0.75)
			var strut_pt: Vector3 = pos + right * (s_val * 11.4)
			x_struts.append(Transform3D(basis, Vector3(strut_pt.x, pos.y - 0.55, strut_pt.z)))

			# Connecting gangway bridge linking consecutive market decks along the promenade
			var link_pt: Vector3 = deck_center - out_x * 2.8 + Vector3(0.0, surface_y - 0.14 - deck_center.y, 0.0)
			if prev_deck_link[side_idx] != Vector3.ZERO:
				var span_d: float = prev_deck_link[side_idx].distance_to(link_pt)
				if span_d > 4.0 and span_d < 16.5:
					x_gangways.append(_make_span_xform(prev_deck_link[side_idx], link_pt, 1.0))
			prev_deck_link[side_idx] = link_pt

			# Utility pole on inner edge + sagging cable bundle to previous pole & shop roof
			var pole_pos: Vector3 = deck_center - out_x * 4.3 + along * (-4.4 if side_idx == 0 else 4.4)
			var pole_xf := Transform3D(basis, Vector3(pole_pos.x, surface_y - 0.05, pole_pos.z))
			x_utility_poles.append(pole_xf)
			_add_showcase_collider(shape_pole, Transform3D(basis, Vector3(pole_pos.x, surface_y + 2.55, pole_pos.z)))
			var pole_top := Vector3(pole_pos.x, surface_y + 4.95, pole_pos.z)
			if prev_pole_top[side_idx] != Vector3.ZERO and prev_pole_top[side_idx].distance_to(pole_top) < 22.0:
				cable_spans.append({"a": prev_pole_top[side_idx], "b": pole_top, "sag": 1.35})
			prev_pole_top[side_idx] = pole_top

			# Upper 2nd-story mezzanine catwalk + diagonal staircase on alternating hubs
			var has_mezz: bool = ((h_idx + side_idx) % 2 == 0)
			var mezz_y: float = surface_y + 3.15
			var mezz_center: Vector3 = deck_center + out_x * 2.4
			if has_mezz:
				var mezz_xf := Transform3D(basis, Vector3(mezz_center.x, mezz_y, mezz_center.z))
				x_mezz_decks.append(mezz_xf)
				_add_showcase_collider(shape_mezz, mezz_xf)
				for pz: float in [-3.4, 3.4]:
					for px: float in [-1.8, 1.8]:
						var mp: Vector3 = mezz_center + along * pz + out_x * px
						x_mezz_posts.append(Transform3D(basis.scaled(Vector3(1.0, 3.25, 1.0)), Vector3(mp.x, surface_y + 1.575, mp.z)))
				var stair_pos: Vector3 = mezz_center - out_x * 2.55 + along * (3.6 if side_idx == 0 else -3.6)
				x_stairs.append(Transform3D(basis, Vector3(stair_pos.x, surface_y - 0.04, stair_pos.z)))

			# --- 1. 3 Distinct Multi-Part Shop Archetypes (with bare-steel tool racks, hoists & fabric awnings) ---
			var shop_arch: int = (h_idx * 2 + side_idx) % 3
			var stall_pos: Vector3 = deck_center + out_x * 2.0 + along * (-2.2 if side_idx == 0 else 2.2)
			var stall_basis: Basis = basis.rotated(Vector3.UP, rng.randf_range(-0.10, 0.10))
			var shop_xf := Transform3D(stall_basis, Vector3(stall_pos.x, surface_y - 0.04, stall_pos.z))
			x_shop_interiors.append(shop_xf)
			x_shop_tools.append(shop_xf)
			_add_showcase_collider(shape_shop, Transform3D(stall_basis, Vector3(stall_pos.x, surface_y + 1.75, stall_pos.z)))

			if shop_arch == 0:
				x_shop_garages.append(shop_xf)
				x_garage_roofs.append(shop_xf)
			elif shop_arch == 1:
				x_shop_kiosks.append(shop_xf)
				x_kiosk_roofs.append(shop_xf)
				x_fabric_awnings.append(shop_xf)
			else:
				x_shop_shacks.append(shop_xf)
				x_shack_roofs.append(shop_xf)
				x_fabric_awnings.append(Transform3D(stall_basis, Vector3(stall_pos.x, surface_y - 0.18, stall_pos.z)))

			# Interior hanging warm tungsten lamp + counter worklight
			var lamp_in: Vector3 = stall_pos - stall_basis.x * 0.45 + Vector3(0.0, 2.15, 0.0)
			x_market_lights.append(Transform3D(stall_basis.scaled(Vector3(0.24, 0.18, 1.55)), lamp_in))
			c_market_lights.append(Color(1.0, 0.64, 0.26) * 1.80)
			var lamp_eave: Vector3 = stall_pos - stall_basis.x * 2.15 + Vector3(0.0, 2.28, -0.8)
			x_market_lights.append(Transform3D(stall_basis.scaled(Vector3(0.26, 0.26, 0.26)), lamp_eave))
			c_market_lights.append(Color(1.0, 0.58, 0.22) * 1.90)

			# Overhead cables & rusted pipe span from pole to shop roof & between shops
			var roof_hook := Vector3(stall_pos.x, surface_y + 3.05, stall_pos.z) - stall_basis.x * 1.1
			cable_spans.append({"a": pole_top, "b": roof_hook, "sag": 0.65})
			if prev_roof_pipe[side_idx] != Vector3.ZERO and prev_roof_pipe[side_idx].distance_to(roof_hook) < 20.0:
				x_overhead_pipes.append(_make_span_xform(prev_roof_pipe[side_idx], roof_hook, 1.0))
			prev_roof_pipe[side_idx] = roof_hook

			# --- 2. Slim Framed Bracket Signs (with camera collision) ---
			var sign_z_axis: Vector3 = (-out_x * 0.85 - fwd * 0.52).normalized()
			var sign_x_axis: Vector3 = Vector3.UP.cross(sign_z_axis).normalized()
			var sign_basis := Basis(sign_x_axis, Vector3.UP, sign_z_axis)
			var sign_h: float = 4.95 if shop_arch == 2 else 3.25
			var sign_pos: Vector3 = stall_pos - stall_basis.x * 2.05 + Vector3(0.0, sign_h, 0.0)
			var sign_xf := Transform3D(sign_basis, sign_pos)
			x_slim_frames.append(sign_xf)
			_add_showcase_collider(shape_sign, sign_xf)
			var face_pos: Vector3 = sign_pos + sign_basis.z * 0.045
			if (h_idx + side_idx) % 2 == 0:
				x_holo_faces_a.append(Transform3D(sign_basis, face_pos))
			else:
				x_holo_faces_b.append(Transform3D(sign_basis, face_pos))
			var strip_pos: Vector3 = stall_pos - stall_basis.x * 2.25 + stall_basis.z * 2.15 + Vector3(0.0, 1.85, 0.0)
			x_holo_strips.append(Transform3D(sign_basis, strip_pos))

			# --- 3. Wrecked Futuristic Vehicles (4 separated materials: Painted Chassis, Rubber Tires, Bare Steel Engine, Cracked Glass) ---
			var car_pos: Vector3 = deck_center - out_x * 1.9 + along * (2.4 if side_idx == 0 else -2.4)
			var car_yaw: float = rng.randf_range(-0.45, 0.45) + (PI if (h_idx % 2 == 1) else 0.0)
			var car_b: Basis = basis.rotated(Vector3.UP, car_yaw)
			var car_xf := Transform3D(car_b, Vector3(car_pos.x, surface_y - 0.04, car_pos.z))
			if (h_idx + side_idx) % 2 == 0:
				x_coupe_chassis.append(car_xf)
				x_coupe_tires.append(car_xf)
				x_coupe_engines.append(car_xf)
				x_coupe_glass.append(car_xf)
			else:
				x_truck_chassis.append(car_xf)
				x_truck_tires.append(car_xf)
				x_truck_engines.append(car_xf)
				x_truck_glass.append(car_xf)
			_add_spark_emitter(Vector3(car_pos.x, surface_y + 0.95, car_pos.z) + car_b.z * 1.15, false)
			if (h_idx + side_idx) % 2 == 0:
				_add_smoke_emitter(Vector3(car_pos.x, surface_y + 1.0, car_pos.z), false)

			# --- 4. Broken Cyborgs, Hydraulic Robotic Limbs & Flickering Visor Slits ---
			var bench_pos: Vector3 = stall_pos - stall_basis.x * 2.2 + along * (2.6 if side_idx == 0 else -2.6)
			var cy_b: Basis = basis.rotated(Vector3.UP, rng.randf_range(-0.65, 0.65))
			x_cyborg_torsos.append(Transform3D(cy_b, Vector3(bench_pos.x, surface_y + 0.65, bench_pos.z)))
			_register_cyborg_visor(
				Transform3D(cy_b.scaled(Vector3(0.24, 0.06, 0.10)), Vector3(bench_pos.x, surface_y + 1.19, bench_pos.z) - cy_b.z * 0.22),
				(h_idx + side_idx) % 2 == 0
			)
			x_robot_limbs.append(Transform3D(basis.rotated(Vector3.UP, rng.randf_range(0.0, TAU)), car_pos - car_b.x * 1.4 + Vector3(0.0, -0.02, 0.0)))
			x_robot_limbs.append(Transform3D(basis.rotated(Vector3.UP, rng.randf_range(0.0, TAU)), stall_pos - stall_basis.x * 0.9 + Vector3(0.0, 0.80, 0.55)))

			# --- 5. Open Shelved Containers, Finned Generators & Layered Scrap Heaps ---
			if (h_idx + side_idx) % 2 == 0:
				var cont_pos: Vector3 = mezz_center - along * (1.2 if side_idx == 0 else -1.2)
				var cont_y: float = (mezz_y + 0.16) if has_mezz else (surface_y - 0.04)
				var cont_xf := Transform3D(basis.rotated(Vector3.UP, rng.randf_range(-0.16, 0.16)), Vector3(cont_pos.x, cont_y, cont_pos.z))
				x_open_containers.append(cont_xf)
				_add_showcase_collider(shape_cont, Transform3D(cont_xf.basis, cont_xf.origin + Vector3(0.0, 1.2, 0.0)))
				var heap_p: Vector3 = deck_center + out_x * 2.4 - along * (3.6 if side_idx == 0 else -3.6)
				x_scrap_heaps.append(Transform3D(basis.rotated(Vector3.UP, rng.randf_range(0.0, TAU)), Vector3(heap_p.x, surface_y - 0.04, heap_p.z)))
				_add_ember_emitter(Vector3(heap_p.x, surface_y + 0.55, heap_p.z), false)
			else:
				var pump_pos: Vector3 = deck_center + out_x * 2.6 - along * (2.6 if side_idx == 0 else -2.6)
				x_pumps.append(Transform3D(basis.rotated(Vector3.UP, rng.randf_range(-0.25, 0.25)), Vector3(pump_pos.x, surface_y - 0.04, pump_pos.z)))
				_add_smoke_emitter(Vector3(pump_pos.x, surface_y + 1.85, pump_pos.z), false)
				_add_spark_emitter(Vector3(bench_pos.x, surface_y + 1.0, bench_pos.z), false)
				_add_ember_emitter(Vector3(bench_pos.x, surface_y + 0.5, bench_pos.z), false)

			# --- 6. 3 Multi-Material Cyborg Pedestrian Archetypes (Mechanic, Scavenger, Vendor) ---
			# Arch 1: Scrap Scavenger walking & carrying parts along market promenade
			var walk_a: Vector3 = deck_center - out_x * 3.1 - along * 3.8
			var walk_b: Vector3 = deck_center - out_x * 3.1 + along * 3.8
			walk_a.y = surface_y
			walk_b.y = surface_y
			_register_pedestrian(1, walk_a, walk_b, rng.randf(), rng.randf_range(0.11, 0.16), rng.randf_range(0.96, 1.04), 0.0)
			# Arch 2: Armored Vendor standing at shop counter
			var shop_p: Vector3 = stall_pos - stall_basis.x * 2.35 + stall_basis.z * rng.randf_range(-0.6, 0.6)
			shop_p.y = surface_y
			_register_pedestrian(2, shop_p, shop_p, rng.randf(), 0.0, rng.randf_range(0.97, 1.05), atan2(stall_basis.x.x, stall_basis.x.z))
			# Arch 0: Cyber-Mechanic leaning & working over wrecked car engine hood / bench
			var mech_p: Vector3 = car_pos + car_b.z * 2.55
			mech_p.y = surface_y
			_register_pedestrian(0, mech_p, mech_p, rng.randf(), 0.0, rng.randf_range(0.96, 1.04), atan2(-car_b.z.x, -car_b.z.z))

	# Grounded Heavy Truss & Concrete Curb Infrastructure
	_add_static_batch("Showcase_MarketDecks", _create_apron_mesh(10.8, 0.72, 11.4), _mat_deck_matte, x_decks, 1.0, 290.0, 210.0)
	_add_static_batch("Showcase_CurbFoundations", _create_curb_foundation_mesh(), _mat_concrete_caisson, x_curbs, 1.0, 290.0, 210.0)
	_add_static_batch("Showcase_MarketStruts", _create_cantilever_strut_mesh(), _mat_scrap_metal, x_struts, 1.0, 270.0, 195.0)
	_add_static_batch("Showcase_TrussPiers", _create_cross_braced_truss_pier_mesh(), _mat_scrap_metal, x_truss_piers, 1.0, 300.0, 215.0)
	_add_static_batch("Showcase_CaissonFootings", _create_caisson_footing_mesh(), _mat_concrete_caisson, x_caissons, 1.0, 300.0, 215.0)
	_add_static_batch("Showcase_KneeBraces", _create_knee_brace_mesh(), _mat_scrap_metal, x_knee_braces, 1.0, 280.0, 200.0)
	_add_static_batch("Showcase_DeckGangways", _create_gangway_unit_mesh(), _mat_dark_iron, x_gangways, 1.0, 270.0, 195.0)
	_add_static_batch("Showcase_StairsAndLadders", _create_staircase_mesh(), _mat_scrap_metal, x_stairs, 0.85, 250.0, 185.0)
	_add_static_batch("Showcase_MezzanineDecks", _create_apron_mesh(5.0, 0.38, 8.6), _mat_dark_iron, x_mezz_decks, 1.0, 270.0, 195.0)
	_add_static_batch("Showcase_MezzaninePosts", ProceduralMeshLib.create_chamfered_deck(0.32, 1.0, 0.32, 0.06), _mat_scrap_metal, x_mezz_posts, 1.0, 260.0, 190.0)

	# 2 Distinct Vehicle Silhouettes across 4 Separated Physical Materials
	_add_static_batch("Showcase_AeroCoupes", _create_showcase_car_chassis_mesh(), _mat_scrap_teal, x_coupe_chassis, 0.85, 240.0, 180.0)
	_add_static_batch("Showcase_AeroCoupeTires", _create_coupe_tires_mesh(), _mat_rubber_tire, x_coupe_tires, 0.85, 230.0, 175.0)
	_add_static_batch("Showcase_AeroCoupeEngines", _create_coupe_engine_mesh(), _mat_bare_steel, x_coupe_engines, 0.85, 230.0, 175.0)
	_add_static_batch("Showcase_AeroCoupeGlass", _create_coupe_glass_mesh(), _mat_cracked_glass, x_coupe_glass, 0.85, 215.0, 165.0)

	_add_static_batch("Showcase_CyberTrucks", _create_cyber_truck_chassis_mesh(), _mat_scrap_rust, x_truck_chassis, 0.85, 240.0, 180.0)
	_add_static_batch("Showcase_CyberTruckTires", _create_truck_tires_mesh(), _mat_rubber_tire, x_truck_tires, 0.85, 230.0, 175.0)
	_add_static_batch("Showcase_CyberTruckEngines", _create_truck_engine_mesh(), _mat_bare_steel, x_truck_engines, 0.85, 230.0, 175.0)
	_add_static_batch("Showcase_CyberTruckGlass", _create_truck_glass_mesh(), _mat_cracked_glass, x_truck_glass, 0.85, 215.0, 165.0)

	# Articulated Cyborgs & Hydraulic Limbs
	_add_static_batch("Showcase_CyborgTorsos", _create_broken_cyborg_torso_mesh(), _mat_cyborg_alloy, x_cyborg_torsos, 0.75, 210.0, 160.0)
	_add_static_batch("Showcase_RoboticLimbs", _create_robotic_limb_mesh(), _mat_bare_steel, x_robot_limbs, 0.75, 200.0, 155.0)

	# 3 Distinct Shop Archetypes + Interiors + Fabric Awnings + Bare-Steel Hoists/Tools
	_add_static_batch("Showcase_ShopGarages", _create_shop_garage_body_mesh(), _mat_shanty_metal, x_shop_garages, 0.90, 265.0, 190.0)
	_add_static_batch("Showcase_GarageRoofs", _create_shop_garage_roof_mesh(), _mat_scrap_rust, x_garage_roofs, 0.90, 265.0, 190.0)
	_add_static_batch("Showcase_ShopKiosks", _create_shop_kiosk_body_mesh(), _mat_scrap_teal, x_shop_kiosks, 0.90, 265.0, 190.0)
	_add_static_batch("Showcase_KioskRoofs", _create_shop_kiosk_roof_mesh(), _mat_scrap_rust, x_kiosk_roofs, 0.90, 265.0, 190.0)
	_add_static_batch("Showcase_ShopShacks", _create_shop_shack_body_mesh(), _mat_shanty_metal, x_shop_shacks, 0.90, 265.0, 190.0)
	_add_static_batch("Showcase_ShackRoofs", _create_shop_shack_roof_mesh(), _mat_scrap_rust, x_shack_roofs, 0.90, 265.0, 190.0)
	_add_static_batch("Showcase_FabricAwnings", _create_fabric_awning_mesh(), _mat_fabric_awning, x_fabric_awnings, 0.85, 250.0, 185.0)
	_add_static_batch("Showcase_ShopInteriors", _create_shop_interior_workbench_mesh(), _mat_shop_interior, x_shop_interiors, 0.80, 220.0, 165.0)
	_add_static_batch("Showcase_ShopToolsAndHoists", _create_shop_tools_hoist_mesh(), _mat_bare_steel, x_shop_tools, 0.80, 220.0, 165.0)
	_add_static_color_batch("Showcase_MarketLights", _create_box_beacon_mesh(), _mat_unshaded_lights, x_market_lights, c_market_lights, 0.85, 240.0, 180.0)

	# Containers, Finned Generators, Scrap Heaps & Utilities
	_add_static_batch("Showcase_OpenContainers", _create_open_container_mesh(), _mat_scrap_rust, x_open_containers, 0.85, 265.0, 195.0)
	_add_static_batch("Showcase_PumpMachinery", _create_pump_machinery_mesh(), _mat_bare_steel, x_pumps, 0.80, 235.0, 180.0)
	_add_static_batch("Showcase_ScrapHeaps", _create_dense_scrap_heap_mesh(), _mat_rubber_tire, x_scrap_heaps, 0.80, 230.0, 175.0)
	_add_static_batch("Showcase_UtilityPoles", _create_utility_pole_mesh(), _mat_dark_iron, x_utility_poles, 0.85, 260.0, 190.0)
	_add_static_batch("Showcase_OverheadPipes", _create_unit_pipe_span_mesh(), _mat_scrap_rust, x_overhead_pipes, 0.85, 255.0, 185.0)

	if cable_spans.size() > 0:
		_showcase_cables_mi = MeshInstance3D.new()
		_showcase_cables_mi.name = "Showcase_MarketCables"
		_showcase_cables_mi.mesh = _build_showcase_cables_mesh(cable_spans)
		_showcase_cables_mi.material_override = _mat_dark_iron
		_showcase_cables_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_showcase_cables_mi.visibility_range_end = 255.0
		add_child(_showcase_cables_mi)

	# Slim Bracket Holo Signs (replaces giant roof blocks)
	_add_static_batch("Showcase_SlimSignFrames", _create_slim_sign_frame_mesh(2.6, 1.25), _mat_dark_iron, x_slim_frames, 0.85, 245.0, 180.0)
	var ad_quad := QuadMesh.new()
	ad_quad.size = Vector2(2.5, 1.15)
	_add_static_batch("Showcase_HoloFacesA", ad_quad, _mat_holo_ad_a, x_holo_faces_a, 0.85, 245.0, 180.0)
	_add_static_batch("Showcase_HoloFacesB", ad_quad, _mat_holo_ad_b, x_holo_faces_b, 0.85, 245.0, 180.0)
	var strip_quad := QuadMesh.new()
	strip_quad.size = Vector2(0.70, 1.65)
	_add_static_batch("Showcase_HoloStrips", strip_quad, _mat_holo_strip, x_holo_strips, 0.75, 215.0, 165.0)


# ==============================================================================
# ZONE C: BATTLE DISTRICT (frac 0.67 .. 1.00)
# ==============================================================================

func _build_zone_c_battle_district(rng: RandomNumberGenerator) -> void:
	var x_collapsed_aprons: Array[Transform3D] = []
	var x_trusses: Array[Transform3D] = []
	var x_pylons: Array[Transform3D] = []
	var x_footings: Array[Transform3D] = []

	var x_wrecks: Array[Transform3D] = []
	var x_turrets: Array[Transform3D] = []
	var x_shields: Array[Transform3D] = []
	var x_barricades: Array[Transform3D] = []
	var x_hazard_glows: Array[Transform3D] = []
	var c_hazard_glows: Array[Color] = []

	var samples: int = 30
	for i in range(samples):
		var frac: float = lerpf(0.678, 0.968, float(i) / float(samples - 1))
		if not _is_frac_clear(frac):
			continue
		var f: Dictionary = _spline.sample_track(frac * _spline.loop_length)
		var pos: Vector3 = f["pos"]
		var right: Vector3 = _flat_right(f)

		for side_idx in range(2):
			var s_val: float = -1.0 if side_idx == 0 else 1.0
			var use_grounded: bool = ((i + side_idx) % 2 == 1)
			var basis: Basis = _outward_basis(right, s_val)
			var along: Vector3 = basis.z

			if use_grounded:
				# Grounded battle deck / ruined bastion anchored to GROUND_Y = -20.0
				var plat_lat: float = rng.randf_range(13.8, 15.8)
				var plat_center: Vector3 = pos + right * (s_val * plat_lat)
				if not _is_spot_clear(plat_center, 4.2, false, pos.y + 6.0):
					continue
				if not _is_extent_frac_clear(plat_center, along, 3.8):
					continue
				_register_cluster(plat_center, 3.8)

				var plat_y: float = pos.y - rng.randf_range(0.30, 0.90)
				var surface_y: float = plat_y + 0.30
				x_collapsed_aprons.append(Transform3D(basis.scaled(Vector3(1.25, 1.0, 1.05)), Vector3(plat_center.x, plat_y, plat_center.z)))
				_append_grounded_pylons(plat_center, plat_y - 0.22, basis, 2.2, x_pylons, x_footings)

				# Exposed truss under inner lip bridging toward highway hull
				var truss_pt: Vector3 = pos + right * (s_val * 11.2)
				x_trusses.append(Transform3D(basis, Vector3(truss_pt.x, pos.y - 0.60, truss_pt.z)))

				var roll: int = (i + side_idx) % 3
				if roll == 0:
					# Ruined combat turret + scorched blast shields
					var tur_p: Vector3 = plat_center + (right * s_val) * 0.4
					var tur_b: Basis = basis.rotated(Vector3.UP, rng.randf_range(-0.4, 0.4)).rotated(along, rng.randf_range(-0.12, 0.12))
					x_turrets.append(Transform3D(tur_b, Vector3(tur_p.x, surface_y - 0.08, tur_p.z)))
					var sh_p: Vector3 = plat_center - (right * s_val) * 1.9 + along * 2.2
					x_shields.append(Transform3D(basis.rotated(Vector3.UP, rng.randf_range(-0.25, 0.25)), Vector3(sh_p.x, surface_y - 0.08, sh_p.z)))
					x_hazard_glows.append(Transform3D(tur_b.scaled(Vector3(0.42, 0.24, 0.42)), Vector3(tur_p.x, surface_y + 1.05, tur_p.z)))
					c_hazard_glows.append(Color(1.0, 0.30, 0.08) * 1.9)
					_add_spark_emitter(Vector3(tur_p.x, surface_y + 1.25, tur_p.z), true)
					_add_smoke_emitter(Vector3(tur_p.x, surface_y + 1.4, tur_p.z), true)
				elif roll == 1:
					# Mech/vehicle wreckage + scorched barricade
					var wr_p: Vector3 = plat_center + along * 0.8
					var wr_b: Basis = basis.rotated(Vector3.UP, rng.randf_range(-0.55, 0.55)).rotated(along, rng.randf_range(-0.18, 0.18))
					x_wrecks.append(Transform3D(wr_b, Vector3(wr_p.x, surface_y - 0.06, wr_p.z)))
					var bar_p: Vector3 = plat_center - along * 2.6 - (right * s_val) * 1.6
					x_barricades.append(Transform3D(basis.rotated(Vector3.UP, rng.randf_range(-0.3, 0.3)), Vector3(bar_p.x, surface_y - 0.06, bar_p.z)))
					_add_ember_emitter(Vector3(wr_p.x, surface_y + 0.7, wr_p.z), true)
					_add_smoke_emitter(Vector3(wr_p.x, surface_y + 1.1, wr_p.z), true)
				else:
					# Twin blast shields + scorched barricade + wreck
					var sh1: Vector3 = plat_center - (right * s_val) * 1.6 - along * 1.8
					x_shields.append(Transform3D(basis.rotated(Vector3.UP, rng.randf_range(-0.2, 0.2)), Vector3(sh1.x, surface_y - 0.06, sh1.z)))
					var bar2: Vector3 = plat_center + along * 2.1 - (right * s_val) * 1.3
					x_barricades.append(Transform3D(basis.rotated(Vector3.UP, rng.randf_range(-0.25, 0.25)), Vector3(bar2.x, surface_y - 0.06, bar2.z)))
					var wr2: Vector3 = plat_center + (right * s_val) * 1.1
					x_wrecks.append(Transform3D(basis.rotated(Vector3.UP, rng.randf_range(-0.5, 0.5)), Vector3(wr2.x, surface_y - 0.06, wr2.z)))
					_add_spark_emitter(Vector3(wr2.x, surface_y + 0.9, wr2.z), true)
					_add_ember_emitter(Vector3(bar2.x, surface_y + 0.6, bar2.z), true)
			else:
				# Destroyed / collapsed outer road-shoulder apron with exposed steel truss bolted to highway edge
				var apron_lat: float = 12.75
				var apron_center: Vector3 = pos + right * (s_val * apron_lat)
				if not _is_spot_clear(apron_center, 3.0, false, pos.y + 5.0):
					continue
				if not _is_extent_frac_clear(apron_center, along, 3.4):
					continue
				_register_cluster(apron_center, 2.8)

				var tilt_rad: float = -rng.randf_range(0.08, 0.18) # Droop outward around Z (along)
				var tilted_basis: Basis = basis.rotated(along, tilt_rad)
				var apron_y: float = pos.y - 0.55
				var surface_y: float = apron_y + 0.22
				x_collapsed_aprons.append(Transform3D(tilted_basis, Vector3(apron_center.x, apron_y, apron_center.z)))

				# Exposed steel truss bolted to highway hull (not tilted, holds broken slab)
				var truss_pt2: Vector3 = pos + right * (s_val * 11.4)
				x_trusses.append(Transform3D(basis, Vector3(truss_pt2.x, pos.y - 0.55, truss_pt2.z)))

				var c_sub: int = (i + side_idx) % 3
				if c_sub == 0:
					var bar_pt: Vector3 = apron_center - (right * s_val) * 1.0
					x_barricades.append(Transform3D(tilted_basis.rotated(Vector3.UP, rng.randf_range(-0.25, 0.25)), Vector3(bar_pt.x, surface_y + 0.05, bar_pt.z)))
					_add_ember_emitter(Vector3(bar_pt.x, surface_y + 0.5, bar_pt.z), true)
				elif c_sub == 1:
					var sh_pt: Vector3 = apron_center - (right * s_val) * 0.9
					x_shields.append(Transform3D(tilted_basis, Vector3(sh_pt.x, surface_y + 0.04, sh_pt.z)))
					_add_spark_emitter(Vector3(sh_pt.x, surface_y + 0.9, sh_pt.z), true)
				else:
					var wr_pt: Vector3 = apron_center - (right * s_val) * 0.4
					x_wrecks.append(Transform3D(tilted_basis.rotated(Vector3.UP, rng.randf_range(-0.4, 0.4)), Vector3(wr_pt.x, surface_y + 0.04, wr_pt.z)))
					_add_smoke_emitter(Vector3(wr_pt.x, surface_y + 1.1, wr_pt.z), true)
					_add_ember_emitter(Vector3(wr_pt.x, surface_y + 0.6, wr_pt.z), true)

	_add_static_batch("ZoneC_CollapsedAprons", _create_collapsed_apron_mesh(), _mat_battle_charcoal, x_collapsed_aprons, 1.0, 290.0, 210.0)
	_add_static_batch("ZoneC_ExposedTrusses", _create_exposed_truss_mesh(), _mat_battle_truss, x_trusses, 1.0, 285.0, 205.0)
	_add_static_batch("ZoneC_BattlePylons", ProceduralMeshLib.create_chamfered_deck(1.30, 1.0, 1.30, 0.22), _mat_battle_truss, x_pylons, 1.0, 310.0, 220.0)
	_add_static_batch("ZoneC_BattleFootings", ProceduralMeshLib.create_chamfered_deck(2.8, 1.2, 2.8, 0.25), _mat_battle_charcoal, x_footings, 1.0, 310.0, 220.0)

	_add_static_batch("ZoneC_BattleWrecks", _create_battle_wreck_mesh(), _mat_battle_charcoal, x_wrecks, 0.72, 270.0, 195.0)
	_add_static_batch("ZoneC_RuinedTurrets", _create_ruined_turret_mesh(), _mat_battle_truss, x_turrets, 0.72, 265.0, 195.0)
	_add_static_batch("ZoneC_BlastShields", _create_blast_shield_mesh(), _mat_battle_truss, x_shields, 0.68, 250.0, 185.0)
	_add_static_batch("ZoneC_ScorchedBarricades", _create_scorched_barricade_mesh(), _mat_battle_charcoal, x_barricades, 0.65, 240.0, 180.0)
	_add_static_color_batch("ZoneC_HazardGlows", _create_box_beacon_mesh(), _mat_unshaded_lights, x_hazard_glows, c_hazard_glows, 0.70, 260.0, 190.0)


# ==============================================================================
# POOLED ANIMATED VFX (Sparks, Smoke Plumes, Flickering Wreck Embers)
# ==============================================================================

func _init_pooled_vfx() -> void:
	# Fallback emitter if a zone happened to yield zero emitters
	if _spark_emitters.is_empty():
		var f: Dictionary = _spline.sample_track(0.5 * _spline.loop_length)
		_spark_emitters.append(f["pos"] + _flat_right(f) * 12.0)
		_spark_emitter_zone_c.append(0)
	if _smoke_emitters.is_empty():
		var f2: Dictionary = _spline.sample_track(0.8 * _spline.loop_length)
		_smoke_emitters.append(f2["pos"] + _flat_right(f2) * 12.5)
		_smoke_emitter_zone_c.append(1)
	if _ember_emitters.is_empty():
		var f3: Dictionary = _spline.sample_track(0.75 * _spline.loop_length)
		_ember_emitters.append(f3["pos"] + _flat_right(f3) * 12.0)
		_ember_emitter_zone_c.append(1)

	var track_bounds := AABB(Vector3(-120.0, -40.0, -320.0), Vector3(360.0, 120.0, 480.0))

	# 1. Welding / Battle Sparks Pool
	var mat_spark := StandardMaterial3D.new()
	mat_spark.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat_spark.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat_spark.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat_spark.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	mat_spark.vertex_color_use_as_albedo = true

	var spark_mesh := BoxMesh.new()
	spark_mesh.size = Vector3(0.08, 0.08, 0.55)
	_sparks_mmi = _create_pool_multimesh("VFX_Pool_Sparks", spark_mesh, mat_spark, SPARK_POOL_SIZE, 220.0, track_bounds)

	_spark_pos.resize(SPARK_POOL_SIZE)
	_spark_vel.resize(SPARK_POOL_SIZE)
	_spark_life.resize(SPARK_POOL_SIZE)
	_spark_max_life.resize(SPARK_POOL_SIZE)
	_spark_col.resize(SPARK_POOL_SIZE)
	_spark_emitter_idx.resize(SPARK_POOL_SIZE)

	for i in range(SPARK_POOL_SIZE):
		var e_idx: int = i % _spark_emitters.size()
		_spark_emitter_idx[i] = e_idx
		_respawn_spark(i, true)

	# 2. Smoke Plumes Pool
	var mat_smoke := StandardMaterial3D.new()
	mat_smoke.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat_smoke.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat_smoke.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	mat_smoke.vertex_color_use_as_albedo = true

	var puff_mesh := SphereMesh.new()
	puff_mesh.radius = 0.85
	puff_mesh.height = 1.35
	puff_mesh.radial_segments = 7
	puff_mesh.rings = 4
	_smoke_mmi = _create_pool_multimesh("VFX_Pool_Smoke", puff_mesh, mat_smoke, SMOKE_POOL_SIZE, 260.0, track_bounds)

	_smoke_base.resize(SMOKE_POOL_SIZE)
	_smoke_drift.resize(SMOKE_POOL_SIZE)
	_smoke_phase.resize(SMOKE_POOL_SIZE)
	_smoke_speed.resize(SMOKE_POOL_SIZE)
	_smoke_max_h.resize(SMOKE_POOL_SIZE)
	_smoke_scale.resize(SMOKE_POOL_SIZE)
	_smoke_col.resize(SMOKE_POOL_SIZE)

	var rng := RandomNumberGenerator.new()
	rng.seed = 7711
	for i in range(SMOKE_POOL_SIZE):
		var e_idx: int = i % _smoke_emitters.size()
		var is_c: bool = (_smoke_emitter_zone_c[e_idx] == 1)
		_smoke_base[i] = _smoke_emitters[e_idx] + Vector3(rng.randf_range(-0.35, 0.35), 0.0, rng.randf_range(-0.35, 0.35))
		_smoke_drift[i] = Vector3(rng.randf_range(0.6, 1.8), 0.0, rng.randf_range(-0.7, 0.7))
		_smoke_phase[i] = fmod(float(i) / float(maxi(1, SMOKE_POOL_SIZE / _smoke_emitters.size())) + rng.randf_range(0.0, 0.35), 1.0)
		_smoke_speed[i] = rng.randf_range(0.18, 0.30)
		_smoke_max_h[i] = rng.randf_range(9.0, 15.0) if is_c else rng.randf_range(6.5, 10.5)
		_smoke_scale[i] = rng.randf_range(1.25, 1.95) if is_c else rng.randf_range(0.90, 1.40)
		_smoke_col[i] = Color(0.24, 0.21, 0.24, 1.0) if is_c else Color(0.45, 0.40, 0.36, 1.0)

	# 3. Flickering Wreck Embers Pool
	var mat_ember := StandardMaterial3D.new()
	mat_ember.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat_ember.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat_ember.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat_ember.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	mat_ember.vertex_color_use_as_albedo = true

	var ember_mesh := SphereMesh.new()
	ember_mesh.radius = 0.22
	ember_mesh.height = 0.44
	ember_mesh.radial_segments = 5
	ember_mesh.rings = 3
	_embers_mmi = _create_pool_multimesh("VFX_Pool_Embers", ember_mesh, mat_ember, EMBER_POOL_SIZE, 235.0, track_bounds)

	_ember_base.resize(EMBER_POOL_SIZE)
	_ember_swirl.resize(EMBER_POOL_SIZE)
	_ember_phase.resize(EMBER_POOL_SIZE)
	_ember_speed.resize(EMBER_POOL_SIZE)
	_ember_max_h.resize(EMBER_POOL_SIZE)
	_ember_size.resize(EMBER_POOL_SIZE)
	_ember_col.resize(EMBER_POOL_SIZE)

	for i in range(EMBER_POOL_SIZE):
		var e_idx: int = i % _ember_emitters.size()
		var is_c: bool = (_ember_emitter_zone_c[e_idx] == 1)
		_ember_base[i] = _ember_emitters[e_idx] + Vector3(rng.randf_range(-0.6, 0.6), 0.0, rng.randf_range(-0.6, 0.6))
		_ember_swirl[i] = Vector3(rng.randf_range(0.4, 1.4), rng.randf_range(3.5, 9.0), rng.randf_range(0.0, TAU))
		_ember_phase[i] = rng.randf()
		_ember_speed[i] = rng.randf_range(0.32, 0.62)
		_ember_max_h[i] = rng.randf_range(3.8, 7.5) if is_c else rng.randf_range(2.6, 5.2)
		_ember_size[i] = rng.randf_range(0.65, 1.35)
		_ember_col[i] = Color(1.0, 0.34, 0.08, 1.0) if is_c else Color(1.0, 0.62, 0.14, 1.0)

	# 4. 3 Multi-Material Cyborg Pedestrian Archetype Pools (0=Mechanic, 1=Scavenger, 2=Vendor)
	var arch_names: Array[String] = ["Ped_Mechanic", "Ped_Scavenger", "Ped_Vendor"]
	for a in range(3):
		var cnt: int = _ped_arch_counts[a]
		_ped_arch_active[a] = cnt
		if cnt <= 0:
			continue
		var cloth_mesh := _create_ped_cloth_mesh(a)
		var metal_mesh := _create_ped_metal_mesh(a)
		var accent_mesh := _create_ped_accent_mesh(a)
		_ped_cloth_mmi[a] = _create_pool_multimesh("%s_Cloth" % arch_names[a], cloth_mesh, _mat_ped_cloth[a], cnt, 200.0, track_bounds, false)
		_ped_metal_mmi[a] = _create_pool_multimesh("%s_Metal" % arch_names[a], metal_mesh, _mat_ped_metal, cnt, 200.0, track_bounds, false)
		_ped_accent_mmi[a] = _create_pool_multimesh("%s_Accent" % arch_names[a], accent_mesh, _mat_ped_accent, cnt, 200.0, track_bounds, false)

	# 5. Broken Cyborg Flickering Visor Slits Pool
	_visor_count = _visor_xforms.size()
	_visor_active_count = _visor_count
	if _visor_count > 0:
		_visors_mmi = _create_pool_multimesh(
			"VFX_Pool_CyborgVisors", _create_box_beacon_mesh(), _mat_unshaded_lights, _visor_count, 200.0, track_bounds
		)
		for i in range(_visor_count):
			_visors_mmi.multimesh.set_instance_transform(i, _visor_xforms[i])

	# Populate initial frame immediately so headless screenshot capture on frame 1 sees active VFX
	_update_sparks_pool(0.016)
	_update_smoke_pool(0.016)
	_update_embers_pool(0.016)
	_update_pedestrians_pool(0.016)
	_update_cyborg_visors_pool()


func _update_sparks_pool(dt: float) -> void:
	if _sparks_mmi == null or _sparks_mmi.multimesh == null:
		return
	var mm: MultiMesh = _sparks_mmi.multimesh
	var n: int = mini(_spark_active_count, SPARK_POOL_SIZE)
	for i in range(n):
		var life: float = _spark_life[i] + dt
		var max_life: float = _spark_max_life[i]
		if life >= max_life:
			_respawn_spark(i, false)
			life = _spark_life[i]
			max_life = _spark_max_life[i]
		else:
			_spark_life[i] = life

		var p: Vector3 = _spark_pos[i]
		var v: Vector3 = _spark_vel[i]
		v.y -= 13.5 * dt
		p += v * dt
		_spark_pos[i] = p
		_spark_vel[i] = v

		var t: float = clampf(life / max_life, 0.0, 1.0)
		var alpha: float = 1.0 - t * t
		var stretch: float = lerpf(1.3, 0.45, t)
		var dir: Vector3 = v.normalized() if v.length_squared() > 0.001 else Vector3.UP
		var side_v: Vector3 = dir.cross(Vector3.UP)
		if side_v.length_squared() < 0.001:
			side_v = Vector3.RIGHT
		else:
			side_v = side_v.normalized()
		var up_v: Vector3 = side_v.cross(dir).normalized()
		var b := Basis(side_v * 0.9, up_v * 0.9, dir * stretch)
		mm.set_instance_transform(i, Transform3D(b, p))

		var bc: Color = _spark_col[i]
		mm.set_instance_color(i, Color(bc.r, bc.g * (1.0 - 0.35 * t), bc.b * (1.0 - 0.55 * t), alpha))


func _respawn_spark(i: int, stagger_phase: bool) -> void:
	var e_idx: int = (_spark_emitter_idx[i] + (0 if stagger_phase else 1)) % _spark_emitters.size()
	_spark_emitter_idx[i] = e_idx
	var origin: Vector3 = _spark_emitters[e_idx]
	var is_c: bool = (_spark_emitter_zone_c[e_idx] == 1)

	var vx: float = (_next_fast_rand() - 0.5) * 8.5
	var vy: float = 2.8 + _next_fast_rand() * 5.2
	var vz: float = (_next_fast_rand() - 0.5) * 8.5
	var max_l: float = 0.32 + _next_fast_rand() * 0.38
	var init_l: float = _next_fast_rand() * max_l if stagger_phase else 0.0

	var vel := Vector3(vx, vy, vz)
	var pos: Vector3 = origin + vel * init_l + Vector3(0.0, -0.5 * 13.5 * init_l * init_l, 0.0)
	vel.y -= 13.5 * init_l

	_spark_pos[i] = pos
	_spark_vel[i] = vel
	_spark_life[i] = init_l
	_spark_max_life[i] = max_l
	if is_c:
		_spark_col[i] = Color(1.0, 0.56, 0.16, 1.0) * 1.9
	else:
		_spark_col[i] = (Color(0.45, 0.95, 1.0, 1.0) if (i % 3 == 0) else Color(1.0, 0.78, 0.25, 1.0)) * 1.9


func _update_smoke_pool(dt: float) -> void:
	if _smoke_mmi == null or _smoke_mmi.multimesh == null:
		return
	var mm: MultiMesh = _smoke_mmi.multimesh
	var n: int = mini(_smoke_active_count, SMOKE_POOL_SIZE)
	for i in range(n):
		var phase: float = fmod(_smoke_phase[i] + _smoke_speed[i] * dt, 1.0)
		_smoke_phase[i] = phase
		var base: Vector3 = _smoke_base[i]
		var drift: Vector3 = _smoke_drift[i]
		var rise: float = phase * _smoke_max_h[i]
		var s_base: float = _smoke_scale[i]
		var s_xy: float = s_base * lerpf(0.65, 2.35, phase)
		var s_y: float = s_base * lerpf(0.60, 1.85, phase)
		var pos := Vector3(base.x + drift.x * phase, base.y + rise, base.z + drift.z * phase)
		var alpha: float = sin(phase * PI) * 0.28
		mm.set_instance_transform(i, Transform3D(Basis.IDENTITY.scaled(Vector3(s_xy, s_y, s_xy)), pos))
		var c: Color = _smoke_col[i]
		mm.set_instance_color(i, Color(c.r, c.g, c.b, alpha))


func _update_embers_pool(dt: float) -> void:
	if _embers_mmi == null or _embers_mmi.multimesh == null:
		return
	var mm: MultiMesh = _embers_mmi.multimesh
	var n: int = mini(_ember_active_count, EMBER_POOL_SIZE)
	for i in range(n):
		var phase: float = fmod(_ember_phase[i] + _ember_speed[i] * dt, 1.0)
		_ember_phase[i] = phase
		var base: Vector3 = _ember_base[i]
		var swirl: Vector3 = _ember_swirl[i]
		var ang: float = _vfx_time * 2.4 + swirl.z + phase * TAU
		var r: float = swirl.x * (0.35 + 0.65 * phase)
		var pos := Vector3(base.x + cos(ang) * r, base.y + phase * swirl.y * 0.55 + phase * _ember_max_h[i] * 0.5, base.z + sin(ang) * r)

		var flicker: float = 0.55 + 0.45 * sin(_vfx_time * 14.0 + float(i) * 1.9)
		var sz: float = _ember_size[i] * (0.65 + 0.55 * flicker) * (1.0 - phase * 0.65)
		mm.set_instance_transform(i, Transform3D(Basis.IDENTITY.scaled(Vector3(sz, sz * 1.4, sz)), pos))

		var c: Color = _ember_col[i]
		var alpha: float = sin(phase * PI) * flicker
		mm.set_instance_color(i, Color(c.r * 1.8, c.g * (1.2 + 0.5 * flicker), c.b, alpha))


func _update_pedestrians_pool(dt: float) -> void:
	var n: int = _ped_phase.size()
	for i in range(n):
		var a: int = _ped_arch[i]
		var slot: int = _ped_slot[i]
		if slot >= _ped_arch_active[a]:
			continue
		var m_c: MultiMeshInstance3D = _ped_cloth_mmi[a]
		var m_m: MultiMeshInstance3D = _ped_metal_mmi[a]
		var m_a: MultiMeshInstance3D = _ped_accent_mmi[a]
		if m_c == null or m_m == null or m_a == null:
			continue

		var spd: float = _ped_speed[i]
		var sc: float = _ped_scale[i]
		var pa: Vector3 = _ped_pos_a[i]
		var pb: Vector3 = _ped_pos_b[i]
		var xf: Transform3D
		if spd > 0.001 and pa.distance_squared_to(pb) > 0.01:
			var phase: float = fmod(_ped_phase[i] + spd * dt, 1.0)
			_ped_phase[i] = phase
			var forward_walk: bool = (phase < 0.5)
			var u: float = (phase * 2.0) if forward_walk else (2.0 - phase * 2.0)
			var pos: Vector3 = pa.lerp(pb, u)
			pos.y += absf(sin(_vfx_time * 7.2 + float(i) * 1.3)) * 0.055
			var move_dir: Vector3 = (pb - pa) if forward_walk else (pa - pb)
			var yaw: float = atan2(move_dir.x, move_dir.z)
			xf = Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3(sc, sc, sc)), pos)
		else:
			if (_vfx_frame_idx & 1) == 1 and _vfx_frame_idx > 1:
				continue
			var sway: float = sin(_vfx_time * 2.0 + float(i) * 2.1) * (0.28 if a == 0 else 0.16)
			var yaw_idle: float = _ped_yaw_idle[i] + sway
			xf = Transform3D(Basis(Vector3.UP, yaw_idle).scaled(Vector3(sc, sc, sc)), pa)

		m_c.multimesh.set_instance_transform(slot, xf)
		m_m.multimesh.set_instance_transform(slot, xf)
		m_a.multimesh.set_instance_transform(slot, xf)


func _update_cyborg_visors_pool() -> void:
	if _visors_mmi == null or _visors_mmi.multimesh == null:
		return
	var mm: MultiMesh = _visors_mmi.multimesh
	var n: int = mini(_visor_active_count, _visor_count)
	for i in range(n):
		var s1: float = sin(_vfx_time * _visor_freq[i] + _visor_phase[i])
		var s2: float = sin(_vfx_time * (_visor_freq[i] * 2.7) + _visor_phase[i] * 1.7)
		var blink: float = 0.15 if (s1 * s2 > 0.42) else (0.75 + 0.25 * s1)
		var bc: Color = _visor_base_col[i]
		mm.set_instance_color(i, Color(bc.r * blink, bc.g * blink, bc.b * blink, 1.0))


func _next_fast_rand() -> float:
	_spark_rng_state = (_spark_rng_state * 1664525 + 1013904223) & 0x7fffffff
	return float(_spark_rng_state) / 2147483647.0


# ==============================================================================
# PLACEMENT & GROUNDING HELPERS
# ==============================================================================

func _is_frac_clear(frac: float) -> bool:
	var f_norm: float = fposmod(frac, 1.0)
	for af: float in AVOID_FRACS:
		var d: float = absf(f_norm - af)
		d = minf(d, 1.0 - d)
		if d < AVOID_HALF_WIN:
			return false
	return true


func _is_extent_frac_clear(center: Vector3, along: Vector3, half_len: float) -> bool:
	for dz: float in [-half_len, 0.0, half_len]:
		var p: Vector3 = center + along * dz
		var off: float = _spline.get_closest_offset(p)
		if not _is_frac_clear(off / _spline.loop_length):
			return false
	return true


func _is_spot_clear(world_pos: Vector3, radius: float, avoid_monorail: bool, top_y: float) -> bool:
	var off: float = _spline.get_closest_offset(world_pos)
	var closest_frac: float = fposmod(off / _spline.loop_length, 1.0)
	if not _is_frac_clear(closest_frac):
		return false
	var tp: Vector3 = _spline.curve.sample_baked(off, true)
	var dist_track: float = Vector2(world_pos.x - tp.x, world_pos.z - tp.z).length()
	if dist_track < (MIN_LATERAL + radius):
		return false

	# Keep clear of lower traffic viaducts (x = -34.25 and x = 184.25, z = -310..130)
	if world_pos.z >= -312.0 - radius and world_pos.z <= 132.0 + radius:
		if absf(world_pos.x - (-34.25)) < (5.5 + radius):
			return false
		if absf(world_pos.x - 184.25) < (5.5 + radius):
			return false

	# Keep clear of monorail column corridor (x = -24.0, z = -300..100, beam at y=11.5)
	if world_pos.z >= -304.0 - radius and world_pos.z <= 104.0 + radius:
		if absf(world_pos.x - (-24.0)) < (2.4 + radius):
			if avoid_monorail or top_y > 9.5:
				return false

	for c: Dictionary in _placed_clusters:
		var cp: Vector2 = c["pos"]
		var cr: float = float(c["r"])
		if Vector2(world_pos.x, world_pos.z).distance_to(cp) < (radius + cr + 0.4):
			return false

	return true


func _register_cluster(world_pos: Vector3, radius: float) -> void:
	_placed_clusters.append({"pos": Vector2(world_pos.x, world_pos.z), "r": radius})


func _flat_right(f: Dictionary) -> Vector3:
	var fwd: Vector3 = Vector3(f["forward"].x, 0.0, f["forward"].z)
	if fwd.length_squared() < 0.001:
		return Vector3.RIGHT
	return fwd.normalized().cross(Vector3.UP).normalized()


func _outward_basis(right: Vector3, side: float) -> Basis:
	# Right-handed basis where +X points outward away from the highway and +Y is UP.
	var outward: Vector3 = right * side
	var along: Vector3 = outward.cross(Vector3.UP).normalized()
	return Basis(outward, Vector3.UP, along)


func _append_grounded_pylons(
	center: Vector3,
	underside_y: float,
	basis: Basis,
	half_span_z: float,
	x_pylons: Array[Transform3D],
	x_footings: Array[Transform3D]
) -> void:
	var ground_embed: float = GROUND_Y - 0.45
	var col_h: float = maxf(underside_y - ground_embed, 1.0)
	var col_center_y: float = (underside_y + ground_embed) * 0.5
	var col_basis: Basis = basis.scaled(Vector3(1.0, col_h, 1.0))
	var along: Vector3 = basis.z
	var out_x: Vector3 = basis.x

	for dz: float in [-half_span_z, half_span_z]:
		for dx: float in [-2.2, 2.2]:
			var p_xz: Vector3 = center + along * dz + out_x * dx
			x_pylons.append(Transform3D(col_basis, Vector3(p_xz.x, col_center_y, p_xz.z)))
		var f_xz: Vector3 = center + along * dz
		x_footings.append(Transform3D(basis, Vector3(f_xz.x, GROUND_Y + 0.30, f_xz.z)))


func _add_spark_emitter(pos: Vector3, is_zone_c: bool) -> void:
	_spark_emitters.append(pos)
	_spark_emitter_zone_c.append(1 if is_zone_c else 0)


func _add_smoke_emitter(pos: Vector3, is_zone_c: bool) -> void:
	_smoke_emitters.append(pos)
	_smoke_emitter_zone_c.append(1 if is_zone_c else 0)


func _add_ember_emitter(pos: Vector3, is_zone_c: bool) -> void:
	_ember_emitters.append(pos)
	_ember_emitter_zone_c.append(1 if is_zone_c else 0)


func _register_pedestrian(arch: int, pos_a: Vector3, pos_b: Vector3, phase: float, speed: float, ped_scale: float, yaw_idle: float) -> void:
	var a: int = clampi(arch, 0, 2)
	if _ped_arch_counts[a] >= PED_ARCH_MAX:
		return
	var slot: int = _ped_arch_counts[a]
	_ped_arch_counts[a] = slot + 1
	_ped_arch.append(a)
	_ped_slot.append(slot)
	_ped_pos_a.append(pos_a)
	_ped_pos_b.append(pos_b)
	_ped_phase.append(phase)
	_ped_speed.append(speed)
	_ped_scale.append(ped_scale)
	_ped_yaw_idle.append(yaw_idle)


func _add_showcase_collider(shape: BoxShape3D, xform: Transform3D) -> void:
	if _showcase_collider_body == null:
		return
	var col := CollisionShape3D.new()
	col.shape = shape
	col.transform = xform
	_showcase_collider_body.add_child(col)


func _register_cyborg_visor(xform: Transform3D, is_amber: bool) -> void:
	if _visor_xforms.size() >= VISOR_POOL_MAX:
		return
	_visor_xforms.append(xform)
	_visor_base_col.append((Color(1.0, 0.56, 0.14) if is_amber else Color(0.24, 0.85, 0.92)) * 1.45)
	_visor_freq.append(8.0 + float(_visor_xforms.size() % 5) * 3.1)
	_visor_phase.append(float(_visor_xforms.size()) * 1.37)


func _make_span_xform(p_a: Vector3, p_b: Vector3, cross_scale: float) -> Transform3D:
	var mid: Vector3 = (p_a + p_b) * 0.5
	var d: Vector3 = p_b - p_a
	var len_m: float = maxf(d.length(), 0.2)
	var fwd: Vector3 = d / len_m
	var up: Vector3 = Vector3.UP
	var right: Vector3 = fwd.cross(up)
	if right.length_squared() < 0.001:
		right = Vector3.RIGHT
	else:
		right = right.normalized()
	var ortho_up: Vector3 = right.cross(fwd).normalized()
	return Transform3D(Basis(right * cross_scale, ortho_up * cross_scale, fwd * len_m), mid)


func _build_showcase_cables_mesh(spans: Array[Dictionary]) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var segs: int = 8
	var r: float = 0.055
	for sp: Dictionary in spans:
		var a: Vector3 = sp["a"]
		var b: Vector3 = sp["b"]
		var sag: float = float(sp["sag"])
		for strand in range(2):
			var off_y: float = -0.14 * float(strand)
			for i in range(segs):
				var t0: float = float(i) / float(segs)
				var t1: float = float(i + 1) / float(segs)
				var p0: Vector3 = a.lerp(b, t0) - Vector3(0.0, sin(t0 * PI) * sag - off_y, 0.0)
				var p1: Vector3 = a.lerp(b, t1) - Vector3(0.0, sin(t1 * PI) * sag - off_y, 0.0)
				var dir: Vector3 = (p1 - p0).normalized()
				var side_v: Vector3 = dir.cross(Vector3.UP)
				if side_v.length_squared() < 0.001:
					side_v = Vector3.RIGHT
				else:
					side_v = side_v.normalized()
				var u0: Vector3 = p0 + side_v * r
				var u1: Vector3 = p1 + side_v * r
				var d0: Vector3 = p0 - side_v * r
				var d1: Vector3 = p1 - side_v * r
				var v0: Vector3 = p0 - Vector3(0.0, r, 0.0)
				var v1: Vector3 = p1 - Vector3(0.0, r, 0.0)
				st.add_vertex(u0); st.add_vertex(u1); st.add_vertex(d1)
				st.add_vertex(u0); st.add_vertex(d1); st.add_vertex(d0)
				st.add_vertex(u0); st.add_vertex(v1); st.add_vertex(u1)
				st.add_vertex(u0); st.add_vertex(v0); st.add_vertex(v1)
	st.generate_normals()
	return st.commit()


# ==============================================================================
# MULTIMESH BATCH HELPERS
# ==============================================================================

func _add_static_batch(
	batch_name: String,
	mesh: Mesh,
	mat: Material,
	xforms: Array[Transform3D],
	mobile_ratio: float,
	desktop_range: float,
	mobile_range: float
) -> void:
	if xforms.is_empty():
		return
	var mmi := MultiMeshInstance3D.new()
	mmi.name = batch_name
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = xforms.size()
	mm.visible_instance_count = xforms.size()
	for i in range(xforms.size()):
		mm.set_instance_transform(i, xforms[i])
	mmi.multimesh = mm
	mmi.material_override = mat
	mmi.visibility_range_end = desktop_range
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mmi)
	_static_batches.append({
		"mmi": mmi,
		"full_count": xforms.size(),
		"mobile_ratio": mobile_ratio,
		"desktop_range": desktop_range,
		"mobile_range": mobile_range,
	})


func _add_static_color_batch(
	batch_name: String,
	mesh: Mesh,
	mat: Material,
	xforms: Array[Transform3D],
	colors: Array[Color],
	mobile_ratio: float,
	desktop_range: float,
	mobile_range: float
) -> void:
	if xforms.is_empty():
		return
	var mmi := MultiMeshInstance3D.new()
	mmi.name = batch_name
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = mesh
	mm.instance_count = xforms.size()
	mm.visible_instance_count = xforms.size()
	for i in range(xforms.size()):
		mm.set_instance_transform(i, xforms[i])
		mm.set_instance_color(i, colors[i] if i < colors.size() else Color.WHITE)
	mmi.multimesh = mm
	mmi.material_override = mat
	mmi.visibility_range_end = desktop_range
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mmi)
	_static_batches.append({
		"mmi": mmi,
		"full_count": xforms.size(),
		"mobile_ratio": mobile_ratio,
		"desktop_range": desktop_range,
		"mobile_range": mobile_range,
	})


func _create_pool_multimesh(
	node_name: String,
	mesh: Mesh,
	mat: Material,
	count: int,
	vis_range: float,
	bounds: AABB,
	use_colors: bool = true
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
	mmi.custom_aabb = bounds
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mmi)
	return mmi


# ==============================================================================
# PROCEDURAL ZONE PROP MESHES (Sculpted, beveled, low-poly, GL Compatibility safe)
# ==============================================================================

func _create_apron_mesh(width_x: float, height_y: float, length_z: float) -> ArrayMesh:
	return ProceduralMeshLib.create_chamfered_deck(width_x, height_y, length_z, 0.25)


func _create_cantilever_strut_mesh() -> ArrayMesh:
	# Bolts from highway under-hull (x = -3.85..-3.30, y = -0.85..-0.25) out to apron underside (x = +3.2, y = 0.0).
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var flange := ProceduralMeshLib.create_chamfered_deck(0.9, 0.85, 0.65, 0.10)
	var chord := ProceduralMeshLib.create_chamfered_deck(6.9, 0.34, 0.48, 0.08)
	var diag := ProceduralMeshLib.create_chamfered_deck(6.6, 0.32, 0.42, 0.08)

	for z_off: float in [-2.8, 2.8]:
		st.append_from(flange, 0, Transform3D(Basis.IDENTITY, Vector3(-3.45, -0.58, z_off)))
		st.append_from(chord, 0, Transform3D(Basis.IDENTITY, Vector3(-0.15, -0.14, z_off)))
		var diag_b := Basis(Vector3.FORWARD, -0.16)
		st.append_from(diag, 0, Transform3D(diag_b, Vector3(-0.30, -0.52, z_off)))

	return st.commit()


func _create_pipe_rack_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var post := ProceduralMeshLib.create_chamfered_deck(0.30, 2.5, 0.30, 0.06)
	var beam := ProceduralMeshLib.create_chamfered_deck(1.9, 0.26, 0.32, 0.06)
	for z_off: float in [-3.0, 0.0, 3.0]:
		st.append_from(post, 0, Transform3D(Basis.IDENTITY, Vector3(-0.75, 1.25, z_off)))
		st.append_from(post, 0, Transform3D(Basis.IDENTITY, Vector3(0.75, 1.25, z_off)))
		st.append_from(beam, 0, Transform3D(Basis.IDENTITY, Vector3(0.0, 2.35, z_off)))

	var pipe_mesh := CylinderMesh.new()
	pipe_mesh.top_radius = 0.24
	pipe_mesh.bottom_radius = 0.24
	pipe_mesh.height = 8.4
	pipe_mesh.radial_segments = 8
	var pipe_arr := ArrayMesh.new()
	var pst := SurfaceTool.new()
	pst.create_from(pipe_mesh, 0)
	pst.commit(pipe_arr)
	var pipe_b := Basis(Vector3.RIGHT, PI * 0.5)
	for px: float in [-0.55, 0.0, 0.55]:
		st.append_from(pipe_arr, 0, Transform3D(pipe_b, Vector3(px, 1.85, 0.0)))
		st.append_from(pipe_arr, 0, Transform3D(pipe_b, Vector3(px, 1.15, 0.0)))

	return st.commit()


func _create_junction_box_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var plinth := ProceduralMeshLib.create_chamfered_deck(1.85, 0.32, 2.4, 0.10)
	var cabinet := ProceduralMeshLib.create_chamfered_deck(1.45, 2.1, 1.95, 0.16)
	var hood := ProceduralMeshLib.create_chamfered_deck(1.65, 0.28, 2.15, 0.12)
	st.append_from(plinth, 0, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.16, 0.0)))
	st.append_from(cabinet, 0, Transform3D(Basis.IDENTITY, Vector3(0.0, 1.20, 0.0)))
	st.append_from(hood, 0, Transform3D(Basis.IDENTITY, Vector3(0.0, 2.35, 0.0)))
	return st.commit()


func _create_conduit_gantry_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var mast := ProceduralMeshLib.create_chamfered_deck(0.75, 6.8, 0.85, 0.14)
	var foot := ProceduralMeshLib.create_chamfered_deck(1.5, 0.55, 1.6, 0.14)
	var arm := ProceduralMeshLib.create_chamfered_deck(4.2, 0.65, 0.90, 0.14)
	var brace := ProceduralMeshLib.create_chamfered_deck(2.6, 0.35, 0.45, 0.08)
	st.append_from(foot, 0, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.28, 0.0)))
	st.append_from(mast, 0, Transform3D(Basis.IDENTITY, Vector3(0.0, 3.40, 0.0)))
	st.append_from(arm, 0, Transform3D(Basis.IDENTITY, Vector3(-1.75, 6.65, 0.0)))
	st.append_from(brace, 0, Transform3D(Basis(Vector3.FORWARD, -0.65), Vector3(-1.05, 5.65, 0.0)))
	return st.commit()


func _create_box_beacon_mesh() -> ArrayMesh:
	var b := BoxMesh.new()
	b.size = Vector3(1.0, 1.0, 1.0)
	var st := SurfaceTool.new()
	st.create_from(b, 0)
	var arr := ArrayMesh.new()
	st.commit(arr)
	return arr


func _create_rusted_container_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var hull := ProceduralMeshLib.create_chamfered_deck(2.65, 2.35, 5.4, 0.14)
	var rib := ProceduralMeshLib.create_chamfered_deck(2.74, 2.38, 0.14, 0.04)
	var roof_rail := ProceduralMeshLib.create_chamfered_deck(2.76, 0.18, 5.5, 0.06)
	st.append_from(hull, 0, Transform3D(Basis.IDENTITY, Vector3(0.0, 1.18, 0.0)))
	st.append_from(roof_rail, 0, Transform3D(Basis.IDENTITY, Vector3(0.0, 2.34, 0.0)))
	for rz: float in [-2.3, -1.5, -0.75, 0.0, 0.75, 1.5, 2.3]:
		st.append_from(rib, 0, Transform3D(Basis.IDENTITY, Vector3(0.0, 1.18, rz)))
	return st.commit()


func _create_vehicle_hull_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var chassis := ProceduralMeshLib.create_chamfered_deck(2.15, 0.85, 4.4, 0.28)
	var cab := ProceduralMeshLib.create_chamfered_deck(1.75, 0.80, 2.1, 0.30)
	var pod := ProceduralMeshLib.create_chamfered_deck(2.45, 0.45, 1.0, 0.14)
	st.append_from(chassis, 0, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.50, 0.0)))
	st.append_from(cab, 0, Transform3D(Basis.IDENTITY, Vector3(0.0, 1.18, -0.45)))
	st.append_from(pod, 0, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.38, 1.25)))
	st.append_from(pod, 0, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.38, -1.35)))
	return st.commit()


func _create_mech_husk_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var torso := HumanoidMeshBuilder.build_loft([
		{"y": 0.0, "rx": 0.82, "rz": 0.68},
		{"y": 0.75, "rx": 1.15, "rz": 0.85},
		{"y": 1.65, "rx": 1.35, "rz": 0.92},
		{"y": 2.05, "rx": 0.72, "rz": 0.58},
	], 8, true, true)
	var pauldron := ProceduralMeshLib.create_chamfered_deck(0.95, 0.85, 1.15, 0.25)
	var head := HumanoidMeshBuilder.build_loft([
		{"y": 0.0, "rx": 0.42, "rz": 0.45},
		{"y": 0.45, "rx": 0.36, "rz": 0.40},
		{"y": 0.65, "rx": 0.20, "rz": 0.22},
	], 6, true, true)
	st.append_from(torso, 0, Transform3D(Basis(Vector3.FORWARD, 0.18), Vector3(0.0, 0.0, 0.0)))
	st.append_from(pauldron, 0, Transform3D(Basis(Vector3.FORWARD, -0.35), Vector3(-1.15, 1.55, 0.0)))
	st.append_from(pauldron, 0, Transform3D(Basis(Vector3.FORWARD, 0.45), Vector3(1.10, 1.35, 0.1)))
	st.append_from(head, 0, Transform3D(Basis(Vector3.RIGHT, 0.28), Vector3(-0.12, 1.98, 0.05)))
	return st.commit()


func _create_scrap_pile_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var mound := HumanoidMeshBuilder.build_loft([
		{"y": 0.0, "rx": 2.4, "rz": 2.6},
		{"y": 0.75, "rx": 1.7, "rz": 1.85, "ox": 0.2},
		{"y": 1.45, "rx": 0.85, "rz": 0.95, "ox": -0.15},
		{"y": 1.80, "rx": 0.25, "rz": 0.28},
	], 7, true, true)
	var girder := ProceduralMeshLib.create_chamfered_deck(0.28, 2.2, 0.34, 0.06)
	var slab := ProceduralMeshLib.create_chamfered_deck(1.5, 0.26, 1.8, 0.06)
	st.append_from(mound, 0, Transform3D.IDENTITY)
	st.append_from(girder, 0, Transform3D(Basis(Vector3.FORWARD, 0.55).rotated(Vector3.UP, 0.4), Vector3(0.45, 1.25, 0.2)))
	st.append_from(slab, 0, Transform3D(Basis(Vector3.RIGHT, 0.48), Vector3(-0.35, 0.85, -0.45)))
	return st.commit()


func _create_damaged_machinery_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var base := ProceduralMeshLib.create_chamfered_deck(2.6, 0.65, 2.8, 0.16)
	var drum := HumanoidMeshBuilder.build_loft([
		{"y": 0.0, "rx": 0.95, "rz": 0.95},
		{"y": 1.5, "rx": 0.90, "rz": 0.90},
		{"y": 1.8, "rx": 0.55, "rz": 0.55},
	], 10, true, true)
	var stack := ProceduralMeshLib.create_chamfered_deck(0.65, 2.6, 0.65, 0.12)
	st.append_from(base, 0, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.32, 0.0)))
	st.append_from(drum, 0, Transform3D(Basis(Vector3.RIGHT, 0.18), Vector3(-0.25, 0.55, -0.35)))
	st.append_from(stack, 0, Transform3D(Basis(Vector3.FORWARD, -0.22), Vector3(0.75, 1.45, 0.65)))
	return st.commit()


func _create_shanty_pod_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var body := ProceduralMeshLib.create_chamfered_deck(3.3, 2.35, 3.8, 0.16)
	var roof := ProceduralMeshLib.create_chamfered_deck(3.9, 0.24, 4.3, 0.08)
	var awning := ProceduralMeshLib.create_chamfered_deck(1.4, 0.16, 2.6, 0.05)
	var stack := ProceduralMeshLib.create_chamfered_deck(0.45, 1.45, 0.45, 0.08)
	st.append_from(body, 0, Transform3D(Basis.IDENTITY, Vector3(0.0, 1.18, 0.0)))
	st.append_from(roof, 0, Transform3D(Basis(Vector3.FORWARD, -0.14), Vector3(-0.15, 2.48, 0.0)))
	st.append_from(awning, 0, Transform3D(Basis(Vector3.FORWARD, 0.24), Vector3(-2.10, 2.02, 0.0)))
	st.append_from(stack, 0, Transform3D(Basis.IDENTITY, Vector3(0.85, 2.85, -0.95)))
	return st.commit()


func _create_collapsed_apron_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var slab_a := ProceduralMeshLib.create_chamfered_deck(5.4, 0.52, 4.8, 0.22)
	var slab_b := ProceduralMeshLib.create_chamfered_deck(4.6, 0.48, 4.6, 0.20)
	st.append_from(slab_a, 0, Transform3D(Basis(Vector3.UP, 0.08), Vector3(-0.2, 0.0, -2.1)))
	st.append_from(slab_b, 0, Transform3D(Basis(Vector3.UP, -0.12).rotated(Vector3.FORWARD, -0.06), Vector3(0.25, -0.14, 2.1)))
	return st.commit()


func _create_exposed_truss_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var flange := ProceduralMeshLib.create_chamfered_deck(0.85, 0.90, 0.65, 0.10)
	var chord := ProceduralMeshLib.create_chamfered_deck(7.2, 0.28, 0.38, 0.06)
	var diag := ProceduralMeshLib.create_chamfered_deck(6.8, 0.24, 0.32, 0.06)
	var cross_bar := ProceduralMeshLib.create_chamfered_deck(0.30, 0.28, 6.2, 0.06)

	for z_off: float in [-2.8, 0.0, 2.8]:
		st.append_from(flange, 0, Transform3D(Basis.IDENTITY, Vector3(-3.45, -0.58, z_off)))
		st.append_from(chord, 0, Transform3D(Basis(Vector3.UP, 0.04 if z_off > 0.0 else -0.04), Vector3(0.0, -0.15, z_off)))
		st.append_from(diag, 0, Transform3D(Basis(Vector3.FORWARD, -0.17), Vector3(-0.25, -0.52, z_off)))
	st.append_from(cross_bar, 0, Transform3D(Basis.IDENTITY, Vector3(1.8, -0.22, 0.0)))
	st.append_from(cross_bar, 0, Transform3D(Basis.IDENTITY, Vector3(-1.2, -0.35, 0.0)))
	return st.commit()


func _create_battle_wreck_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var hull := ProceduralMeshLib.create_chamfered_deck(2.8, 1.1, 4.6, 0.30)
	var turret := ProceduralMeshLib.create_chamfered_deck(1.7, 0.72, 2.0, 0.22)
	var barrel := ProceduralMeshLib.create_chamfered_deck(0.24, 0.24, 2.6, 0.06)
	st.append_from(hull, 0, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.55, 0.0)))
	st.append_from(turret, 0, Transform3D(Basis(Vector3.UP, 0.45).rotated(Vector3.FORWARD, 0.16), Vector3(0.15, 1.25, -0.3)))
	st.append_from(barrel, 0, Transform3D(Basis(Vector3.RIGHT, 0.25).rotated(Vector3.UP, 0.45), Vector3(-0.35, 1.45, -1.65)))
	return st.commit()


func _create_ruined_turret_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var base := HumanoidMeshBuilder.build_loft([
		{"y": 0.0, "rx": 1.65, "rz": 1.65},
		{"y": 0.75, "rx": 1.35, "rz": 1.35},
		{"y": 1.10, "rx": 1.15, "rz": 1.15},
	], 8, true, true)
	var head := ProceduralMeshLib.create_chamfered_deck(1.8, 0.92, 2.2, 0.24)
	var gun := ProceduralMeshLib.create_chamfered_deck(0.22, 0.22, 2.4, 0.06)
	st.append_from(base, 0, Transform3D.IDENTITY)
	st.append_from(head, 0, Transform3D(Basis(Vector3.FORWARD, -0.22).rotated(Vector3.UP, 0.35), Vector3(0.0, 1.42, 0.0)))
	st.append_from(gun, 0, Transform3D(Basis(Vector3.RIGHT, -0.32).rotated(Vector3.UP, 0.35), Vector3(-0.75, 1.65, -0.95)))
	st.append_from(gun, 0, Transform3D(Basis(Vector3.RIGHT, -0.18).rotated(Vector3.UP, 0.35), Vector3(-0.45, 1.55, -1.10)))
	return st.commit()


func _create_blast_shield_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var shield := ProceduralMeshLib.create_chamfered_deck(0.55, 2.25, 3.6, 0.14)
	var brace := ProceduralMeshLib.create_chamfered_deck(1.4, 0.36, 0.45, 0.08)
	st.append_from(shield, 0, Transform3D(Basis(Vector3.FORWARD, 0.22), Vector3(0.0, 1.10, 0.0)))
	for bz: float in [-1.1, 1.1]:
		st.append_from(brace, 0, Transform3D(Basis(Vector3.FORWARD, -0.55), Vector3(0.45, 0.52, bz)))
	return st.commit()


func _create_scorched_barricade_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var barrier := ProceduralMeshLib.create_beveled_barrier(3.4, 1.35, 1.15)
	var spike := ProceduralMeshLib.create_chamfered_deck(0.24, 1.9, 0.24, 0.06)
	st.append_from(barrier, 0, Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(0.0, 0.0, 0.0)))
	st.append_from(spike, 0, Transform3D(Basis(Vector3.FORWARD, -0.45).rotated(Vector3.RIGHT, 0.25), Vector3(-0.2, 0.85, -0.9)))
	st.append_from(spike, 0, Transform3D(Basis(Vector3.FORWARD, -0.52).rotated(Vector3.RIGHT, -0.22), Vector3(-0.15, 0.85, 0.9)))
	return st.commit()


# ==============================================================================
# MILESTONE 2A VISUAL POLISH: GROUNDED TRUSS, 3 SHOP ARCHETYPES & HIGH-DETAIL MESHES
# ==============================================================================

func _create_cross_braced_truss_pier_mesh() -> ArrayMesh:
	# Normalized unit-height (-0.5..+0.5) heavy cross-braced steel truss pier (x = ±2.2m)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var col := ProceduralMeshLib.create_chamfered_deck(0.95, 1.0, 0.95, 0.14)
	var girder := ProceduralMeshLib.create_chamfered_deck(5.1, 0.045, 0.55, 0.02)
	var brace := ProceduralMeshLib.create_chamfered_deck(4.6, 0.024, 0.30, 0.01)
	st.append_from(col, 0, Transform3D(Basis.IDENTITY, Vector3(-2.2, 0.0, 0.0)))
	st.append_from(col, 0, Transform3D(Basis.IDENTITY, Vector3(2.2, 0.0, 0.0)))
	for y_g: float in [-0.35, 0.0, 0.35]:
		st.append_from(girder, 0, Transform3D(Basis.IDENTITY, Vector3(0.0, y_g, 0.0)))
	for y_b: float in [-0.18, 0.18]:
		st.append_from(brace, 0, Transform3D(Basis(Vector3.FORWARD, 0.075), Vector3(0.0, y_b, 0.0)))
		st.append_from(brace, 0, Transform3D(Basis(Vector3.FORWARD, -0.075), Vector3(0.0, y_b, 0.0)))
	return st.commit()


func _create_caisson_footing_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var pad := ProceduralMeshLib.create_chamfered_deck(6.6, 1.45, 3.0, 0.24)
	var collar := ProceduralMeshLib.create_chamfered_deck(5.4, 0.85, 2.2, 0.18)
	st.append_from(pad, 0, Transform3D(Basis.IDENTITY, Vector3(0.0, -0.22, 0.0)))
	st.append_from(collar, 0, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.52, 0.0)))
	return st.commit()


func _create_curb_foundation_mesh() -> ArrayMesh:
	# Continuous heavy concrete & steel curb foundation linking market deck edge solidly to highway hull
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var wall := ProceduralMeshLib.create_chamfered_deck(1.5, 1.25, 12.2, 0.16)
	var bolster := ProceduralMeshLib.create_chamfered_deck(2.2, 0.55, 12.2, 0.14)
	st.append_from(wall, 0, Transform3D.IDENTITY)
	st.append_from(bolster, 0, Transform3D(Basis.IDENTITY, Vector3(-0.35, -0.45, 0.0)))
	return st.commit()


func _create_knee_brace_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var cap_beam := ProceduralMeshLib.create_chamfered_deck(7.6, 0.55, 0.95, 0.12)
	var strut := ProceduralMeshLib.create_chamfered_deck(2.8, 0.34, 0.42, 0.06)
	st.append_from(cap_beam, 0, Transform3D(Basis.IDENTITY, Vector3(0.0, 1.10, 0.0)))
	st.append_from(strut, 0, Transform3D(Basis(Vector3.FORWARD, 0.65), Vector3(-3.0, 0.35, 0.0)))
	st.append_from(strut, 0, Transform3D(Basis(Vector3.FORWARD, -0.65), Vector3(3.0, 0.35, 0.0)))
	return st.commit()


func _create_gangway_unit_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var deck := ProceduralMeshLib.create_chamfered_deck(2.2, 0.18, 1.0, 0.04)
	var rail := ProceduralMeshLib.create_chamfered_deck(0.10, 0.85, 1.0, 0.02)
	st.append_from(deck, 0, Transform3D.IDENTITY)
	st.append_from(rail, 0, Transform3D(Basis.IDENTITY, Vector3(-1.02, 0.48, 0.0)))
	st.append_from(rail, 0, Transform3D(Basis.IDENTITY, Vector3(1.02, 0.48, 0.0)))
	return st.commit()


func _create_staircase_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var stringer := ProceduralMeshLib.create_chamfered_deck(0.14, 0.24, 4.1, 0.03)
	var tread := ProceduralMeshLib.create_chamfered_deck(1.25, 0.10, 0.34, 0.02)
	var sb := Basis(Vector3.RIGHT, 0.86)
	st.append_from(stringer, 0, Transform3D(sb, Vector3(-0.62, 1.55, 0.0)))
	st.append_from(stringer, 0, Transform3D(sb, Vector3(0.62, 1.55, 0.0)))
	for s in range(9):
		var t: float = float(s) / 8.0
		st.append_from(tread, 0, Transform3D(Basis.IDENTITY, Vector3(0.0, lerpf(0.20, 2.95, t), lerpf(1.25, -1.25, t))))
	return st.commit()


func _create_utility_pole_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var base := ProceduralMeshLib.create_chamfered_deck(0.65, 0.55, 0.65, 0.10)
	var pole := ProceduralMeshLib.create_chamfered_deck(0.28, 5.2, 0.28, 0.06)
	var xarm := ProceduralMeshLib.create_chamfered_deck(1.6, 0.18, 0.20, 0.04)
	var box := ProceduralMeshLib.create_chamfered_deck(0.55, 0.85, 0.42, 0.06)
	st.append_from(base, 0, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.28, 0.0)))
	st.append_from(pole, 0, Transform3D(Basis.IDENTITY, Vector3(0.0, 2.60, 0.0)))
	st.append_from(xarm, 0, Transform3D(Basis.IDENTITY, Vector3(0.0, 4.95, 0.0)))
	st.append_from(box, 0, Transform3D(Basis.IDENTITY, Vector3(0.28, 2.15, 0.0)))
	return st.commit()


func _create_unit_pipe_span_mesh() -> ArrayMesh:
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.14
	cyl.bottom_radius = 0.14
	cyl.height = 1.0
	cyl.radial_segments = 8
	var arr := ArrayMesh.new()
	var st := SurfaceTool.new()
	st.create_from(cyl, 0)
	st.commit(arr)
	var out := SurfaceTool.new()
	out.begin(Mesh.PRIMITIVE_TRIANGLES)
	var b := Basis(Vector3.RIGHT, PI * 0.5)
	out.append_from(arr, 0, Transform3D(b, Vector3(-0.18, 0.0, 0.0)))
	out.append_from(arr, 0, Transform3D(b, Vector3(0.18, 0.0, 0.0)))
	return out.commit()


func _create_slim_sign_frame_mesh(width: float, height: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var backing := ProceduralMeshLib.create_chamfered_deck(width + 0.14, height + 0.14, 0.06, 0.02)
	var arm := ProceduralMeshLib.create_chamfered_deck(0.10, 0.12, 0.72, 0.02)
	st.append_from(backing, 0, Transform3D.IDENTITY)
	st.append_from(arm, 0, Transform3D(Basis.IDENTITY, Vector3(-width * 0.32, -height * 0.3, -0.36)))
	st.append_from(arm, 0, Transform3D(Basis.IDENTITY, Vector3(width * 0.32, -height * 0.3, -0.36)))
	return st.commit()


func _create_showcase_car_chassis_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Sleek wedge aero-coupe with sculpted wheel arches, split rear fin, open front hood (+Z)
	var sill := ProceduralMeshLib.create_chamfered_deck(1.96, 0.42, 4.4, 0.18)
	var cabin := ProceduralMeshLib.create_chamfered_deck(1.56, 0.56, 1.65, 0.28)
	var rear_haunch := ProceduralMeshLib.create_chamfered_deck(1.92, 0.34, 1.35, 0.16)
	var fin := ProceduralMeshLib.create_chamfered_deck(1.75, 0.10, 0.42, 0.04)
	var open_hood := ProceduralMeshLib.create_chamfered_deck(1.62, 0.10, 1.32, 0.06)
	var fender := ProceduralMeshLib.create_chamfered_deck(0.24, 0.48, 1.38, 0.08)
	st.append_from(sill, 0, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.42, 0.0)))
	st.append_from(cabin, 0, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.90, -0.25)))
	st.append_from(rear_haunch, 0, Transform3D(Basis(Vector3.RIGHT, -0.10), Vector3(0.0, 0.72, -1.55)))
	st.append_from(fin, 0, Transform3D(Basis(Vector3.FORWARD, 0.06), Vector3(0.0, 1.05, -2.05)))
	st.append_from(open_hood, 0, Transform3D(Basis(Vector3.RIGHT, -0.58).rotated(Vector3.FORWARD, 0.08), Vector3(0.0, 1.05, 1.25)))
	st.append_from(fender, 0, Transform3D(Basis.IDENTITY, Vector3(-0.92, 0.66, 1.38)))
	st.append_from(fender, 0, Transform3D(Basis.IDENTITY, Vector3(0.92, 0.66, 1.38)))
	return st.commit()


func _create_coupe_tires_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var wheel_cyl := CylinderMesh.new()
	wheel_cyl.top_radius = 0.42
	wheel_cyl.bottom_radius = 0.42
	wheel_cyl.height = 0.32
	wheel_cyl.radial_segments = 10
	var w_arr := ArrayMesh.new()
	var wst := SurfaceTool.new()
	wst.create_from(wheel_cyl, 0)
	wst.commit(w_arr)
	var wb := Basis(Vector3.FORWARD, PI * 0.5)
	st.append_from(w_arr, 0, Transform3D(wb, Vector3(-1.02, 0.42, 1.38)))
	st.append_from(w_arr, 0, Transform3D(wb, Vector3(1.02, 0.42, 1.38)))
	st.append_from(w_arr, 0, Transform3D(wb.rotated(Vector3.UP, 0.24), Vector3(-1.04, 0.40, -1.35)))
	st.append_from(w_arr, 0, Transform3D(Basis.IDENTITY, Vector3(1.38, 0.16, -1.45)))
	return st.commit()


func _create_coupe_engine_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var eng_block := ProceduralMeshLib.create_chamfered_deck(0.94, 0.44, 0.90, 0.10)
	st.append_from(eng_block, 0, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.74, 1.38)))
	var cyl_pipe := ProceduralMeshLib.create_chamfered_deck(0.14, 0.40, 0.14, 0.04)
	for px: float in [-0.28, 0.28]:
		for pz: float in [1.18, 1.54]:
			st.append_from(cyl_pipe, 0, Transform3D(Basis(Vector3.FORWARD, 0.18 if px < 0.0 else -0.18), Vector3(px, 0.95, pz)))
	var pillar := ProceduralMeshLib.create_chamfered_deck(0.11, 0.72, 0.11, 0.03)
	st.append_from(pillar, 0, Transform3D(Basis(Vector3.RIGHT, 0.58), Vector3(-0.74, 0.98, 0.58)))
	st.append_from(pillar, 0, Transform3D(Basis(Vector3.RIGHT, 0.58), Vector3(0.74, 0.98, 0.58)))
	var exh := ProceduralMeshLib.create_chamfered_deck(0.16, 0.16, 0.80, 0.04)
	st.append_from(exh, 0, Transform3D(Basis.IDENTITY, Vector3(-0.55, 0.30, -2.28)))
	st.append_from(exh, 0, Transform3D(Basis.IDENTITY, Vector3(0.55, 0.30, -2.28)))
	return st.commit()


func _create_coupe_glass_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var windshield := ProceduralMeshLib.create_chamfered_deck(1.36, 0.06, 0.76, 0.02)
	var side_win := ProceduralMeshLib.create_chamfered_deck(0.06, 0.36, 0.95, 0.02)
	st.append_from(windshield, 0, Transform3D(Basis(Vector3.RIGHT, 0.58), Vector3(0.0, 0.96, 0.52)))
	st.append_from(side_win, 0, Transform3D(Basis.IDENTITY, Vector3(-0.78, 0.92, -0.25)))
	st.append_from(side_win, 0, Transform3D(Basis.IDENTITY, Vector3(0.78, 0.92, -0.25)))
	return st.commit()


func _create_cyber_truck_chassis_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var frame := ProceduralMeshLib.create_chamfered_deck(2.15, 0.50, 4.75, 0.14)
	var cab := ProceduralMeshLib.create_chamfered_deck(1.98, 1.05, 1.65, 0.18)
	var bed_wall := ProceduralMeshLib.create_chamfered_deck(0.22, 0.62, 2.05, 0.06)
	var bed_tail := ProceduralMeshLib.create_chamfered_deck(2.05, 0.55, 0.22, 0.06)
	var hood := ProceduralMeshLib.create_chamfered_deck(1.85, 0.14, 1.10, 0.05)
	st.append_from(frame, 0, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.52, 0.0)))
	st.append_from(cab, 0, Transform3D(Basis.IDENTITY, Vector3(0.0, 1.24, 0.45)))
	st.append_from(bed_wall, 0, Transform3D(Basis.IDENTITY, Vector3(-0.94, 0.98, -1.25)))
	st.append_from(bed_wall, 0, Transform3D(Basis.IDENTITY, Vector3(0.94, 0.98, -1.25)))
	st.append_from(bed_tail, 0, Transform3D(Basis(Vector3.RIGHT, 0.65), Vector3(0.0, 0.68, -2.35)))
	st.append_from(hood, 0, Transform3D(Basis(Vector3.RIGHT, -0.46), Vector3(0.0, 1.15, 1.68)))
	return st.commit()


func _create_truck_tires_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var wheel_cyl := CylinderMesh.new()
	wheel_cyl.top_radius = 0.48
	wheel_cyl.bottom_radius = 0.48
	wheel_cyl.height = 0.36
	wheel_cyl.radial_segments = 10
	var w_arr := ArrayMesh.new()
	var wst := SurfaceTool.new()
	wst.create_from(wheel_cyl, 0)
	wst.commit(w_arr)
	var wb := Basis(Vector3.FORWARD, PI * 0.5)
	st.append_from(w_arr, 0, Transform3D(wb, Vector3(-1.10, 0.48, 1.55)))
	st.append_from(w_arr, 0, Transform3D(wb.rotated(Vector3.UP, -0.18), Vector3(1.10, 0.48, 1.55)))
	st.append_from(w_arr, 0, Transform3D(wb, Vector3(-1.10, 0.48, -1.45)))
	st.append_from(w_arr, 0, Transform3D(wb, Vector3(1.10, 0.48, -1.45)))
	return st.commit()


func _create_truck_engine_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var bar := ProceduralMeshLib.create_chamfered_deck(1.92, 0.14, 0.14, 0.04)
	var post := ProceduralMeshLib.create_chamfered_deck(0.14, 0.92, 0.14, 0.04)
	var stack := ProceduralMeshLib.create_chamfered_deck(0.16, 1.75, 0.16, 0.04)
	var eng := ProceduralMeshLib.create_chamfered_deck(1.05, 0.48, 0.85, 0.08)
	st.append_from(bar, 0, Transform3D(Basis.IDENTITY, Vector3(0.0, 1.75, -0.45)))
	st.append_from(post, 0, Transform3D(Basis.IDENTITY, Vector3(-0.88, 1.32, -0.45)))
	st.append_from(post, 0, Transform3D(Basis.IDENTITY, Vector3(0.88, 1.32, -0.45)))
	st.append_from(bar, 0, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.56, 2.42)))
	st.append_from(eng, 0, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.86, 1.75)))
	st.append_from(stack, 0, Transform3D(Basis.IDENTITY, Vector3(-1.02, 1.48, -0.22)))
	return st.commit()


func _create_truck_glass_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var front_g := ProceduralMeshLib.create_chamfered_deck(1.68, 0.52, 0.06, 0.02)
	st.append_from(front_g, 0, Transform3D(Basis(Vector3.RIGHT, 0.18), Vector3(0.0, 1.36, 1.28)))
	return st.commit()


func _create_broken_cyborg_torso_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Articulated ribbed chestplate, segmented spine, shoulder sockets, dangling arm, cracked visor head
	var pelvis := ProceduralMeshLib.create_chamfered_deck(0.46, 0.24, 0.32, 0.08)
	var spine := ProceduralMeshLib.create_chamfered_deck(0.18, 0.68, 0.18, 0.05)
	var chest := ProceduralMeshLib.create_chamfered_deck(0.74, 0.42, 0.44, 0.12)
	var rib := ProceduralMeshLib.create_chamfered_deck(0.58, 0.09, 0.36, 0.03)
	var head := HumanoidMeshBuilder.build_loft([
		{"y": 0.0, "rx": 0.17, "rz": 0.20},
		{"y": 0.22, "rx": 0.19, "rz": 0.23},
		{"y": 0.34, "rx": 0.12, "rz": 0.15},
	], 8, true, true)
	var pauldron := ProceduralMeshLib.create_chamfered_deck(0.30, 0.26, 0.34, 0.08)
	var arm := ProceduralMeshLib.create_chamfered_deck(0.14, 0.56, 0.14, 0.04)
	st.append_from(pelvis, 0, Transform3D(Basis.IDENTITY, Vector3(0.0, -0.68, 0.0)))
	st.append_from(spine, 0, Transform3D(Basis(Vector3.RIGHT, 0.16), Vector3(0.0, -0.35, 0.04)))
	st.append_from(rib, 0, Transform3D(Basis(Vector3.RIGHT, 0.14), Vector3(0.0, -0.38, 0.0)))
	st.append_from(rib, 0, Transform3D(Basis(Vector3.RIGHT, 0.14), Vector3(0.0, -0.22, 0.0)))
	st.append_from(chest, 0, Transform3D(Basis(Vector3.RIGHT, 0.18), Vector3(0.0, 0.08, 0.0)))
	st.append_from(head, 0, Transform3D(Basis(Vector3.FORWARD, 0.24).rotated(Vector3.RIGHT, 0.22), Vector3(-0.04, 0.34, 0.05)))
	st.append_from(pauldron, 0, Transform3D(Basis(Vector3.FORWARD, -0.32), Vector3(-0.48, 0.12, 0.0)))
	st.append_from(pauldron, 0, Transform3D(Basis(Vector3.FORWARD, 0.48), Vector3(0.42, 0.02, 0.05)))
	st.append_from(arm, 0, Transform3D(Basis(Vector3.FORWARD, -0.45), Vector3(-0.56, -0.25, 0.08)))
	return st.commit()


func _create_robotic_limb_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var upper := ProceduralMeshLib.create_chamfered_deck(0.15, 0.16, 0.64, 0.04)
	var piston := ProceduralMeshLib.create_chamfered_deck(0.08, 0.08, 0.56, 0.02)
	var joint := ProceduralMeshLib.create_chamfered_deck(0.24, 0.24, 0.24, 0.08)
	var lower := ProceduralMeshLib.create_chamfered_deck(0.13, 0.15, 0.62, 0.04)
	var claw := ProceduralMeshLib.create_chamfered_deck(0.24, 0.08, 0.28, 0.03)
	st.append_from(upper, 0, Transform3D(Basis(Vector3.UP, 0.18), Vector3(-0.18, 0.10, -0.22)))
	st.append_from(piston, 0, Transform3D(Basis(Vector3.UP, 0.18), Vector3(-0.28, 0.16, -0.18)))
	st.append_from(joint, 0, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.14, 0.08)))
	st.append_from(lower, 0, Transform3D(Basis(Vector3.UP, -0.42), Vector3(0.18, 0.11, 0.36)))
	st.append_from(claw, 0, Transform3D(Basis(Vector3.UP, -0.42), Vector3(0.32, 0.10, 0.68)))
	return st.commit()


func _create_shop_garage_body_mesh() -> ArrayMesh:
	# Archetype 1: Mechanic Garage with wide open bay, rolled shutter slats at top, side wall shelves
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var back_wall := ProceduralMeshLib.create_chamfered_deck(0.28, 2.7, 4.8, 0.06)
	var side_wall := ProceduralMeshLib.create_chamfered_deck(3.4, 2.7, 0.26, 0.06)
	var shutter := ProceduralMeshLib.create_chamfered_deck(0.30, 0.62, 4.4, 0.08)
	var pillar := ProceduralMeshLib.create_chamfered_deck(0.34, 2.75, 0.34, 0.06)
	st.append_from(back_wall, 0, Transform3D(Basis.IDENTITY, Vector3(1.45, 1.35, 0.0)))
	st.append_from(side_wall, 0, Transform3D(Basis.IDENTITY, Vector3(-0.15, 1.35, -2.28)))
	st.append_from(side_wall, 0, Transform3D(Basis.IDENTITY, Vector3(-0.15, 1.35, 2.28)))
	st.append_from(pillar, 0, Transform3D(Basis.IDENTITY, Vector3(-1.75, 1.38, -2.25)))
	st.append_from(pillar, 0, Transform3D(Basis.IDENTITY, Vector3(-1.75, 1.38, 2.25)))
	st.append_from(shutter, 0, Transform3D(Basis.IDENTITY, Vector3(-1.72, 2.38, 0.0)))
	return st.commit()


func _create_shop_garage_roof_mesh() -> ArrayMesh:
	# Arched corrugated Quonset-style garage roof + rooftop exhaust stack
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var arch_seg := ProceduralMeshLib.create_chamfered_deck(1.25, 0.14, 5.2, 0.04)
	var rib := ProceduralMeshLib.create_chamfered_deck(1.30, 0.10, 0.18, 0.03)
	var angles: Array[float] = [-0.62, -0.30, 0.0, 0.30, 0.62]
	for idx in range(angles.size()):
		var a: float = angles[idx]
		var cx: float = sin(a) * 1.95 - 0.15
		var cy: float = 2.55 + cos(a) * 0.72
		var b := Basis(Vector3.FORWARD, -a)
		st.append_from(arch_seg, 0, Transform3D(b, Vector3(cx, cy, 0.0)))
		for rz: float in [-1.9, -0.95, 0.0, 0.95, 1.9]:
			st.append_from(rib, 0, Transform3D(b, Vector3(cx, cy + 0.08, rz)))
	var stack := ProceduralMeshLib.create_chamfered_deck(0.36, 1.15, 0.36, 0.06)
	st.append_from(stack, 0, Transform3D(Basis.IDENTITY, Vector3(0.85, 3.35, 1.45)))
	return st.commit()


func _create_shop_kiosk_body_mesh() -> ArrayMesh:
	# Archetype 2: Salvage Kiosk with half-open side shutter, L-counter, and side condenser unit
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var back_wall := ProceduralMeshLib.create_chamfered_deck(0.28, 2.45, 4.2, 0.06)
	var side_wall := ProceduralMeshLib.create_chamfered_deck(2.8, 2.45, 0.24, 0.06)
	var counter := ProceduralMeshLib.create_chamfered_deck(0.88, 1.02, 3.8, 0.08)
	var half_shutter := ProceduralMeshLib.create_chamfered_deck(0.16, 1.15, 1.85, 0.04)
	var ac_unit := ProceduralMeshLib.create_chamfered_deck(0.75, 0.68, 0.95, 0.08)
	st.append_from(back_wall, 0, Transform3D(Basis.IDENTITY, Vector3(1.25, 1.22, 0.0)))
	st.append_from(side_wall, 0, Transform3D(Basis.IDENTITY, Vector3(-0.05, 1.22, -1.98)))
	st.append_from(side_wall, 0, Transform3D(Basis.IDENTITY, Vector3(-0.05, 1.22, 1.98)))
	st.append_from(counter, 0, Transform3D(Basis.IDENTITY, Vector3(-1.35, 0.51, 0.0)))
	st.append_from(half_shutter, 0, Transform3D(Basis.IDENTITY, Vector3(-1.42, 1.85, -0.98)))
	st.append_from(ac_unit, 0, Transform3D(Basis.IDENTITY, Vector3(0.35, 1.68, 2.48)))
	return st.commit()


func _create_shop_kiosk_roof_mesh() -> ArrayMesh:
	# Cantilevered slanted corrugated roof + diagonal awning support struts (awning fabric separated)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var roof := ProceduralMeshLib.create_chamfered_deck(3.8, 0.14, 4.6, 0.05)
	var rib := ProceduralMeshLib.create_chamfered_deck(3.9, 0.10, 0.18, 0.03)
	var strut := ProceduralMeshLib.create_chamfered_deck(1.45, 0.10, 0.12, 0.02)
	var rb := Basis(Vector3.FORWARD, -0.18)
	st.append_from(roof, 0, Transform3D(rb, Vector3(-0.05, 2.62, 0.0)))
	for rz: float in [-1.7, -0.85, 0.0, 0.85, 1.7]:
		st.append_from(rib, 0, Transform3D(rb, Vector3(-0.05, 2.70, rz)))
	st.append_from(strut, 0, Transform3D(Basis(Vector3.FORWARD, -0.68), Vector3(-1.85, 1.78, -1.85)))
	st.append_from(strut, 0, Transform3D(Basis(Vector3.FORWARD, -0.68), Vector3(-1.85, 1.78, 1.85)))
	return st.commit()


func _create_fabric_awning_mesh() -> ArrayMesh:
	# Tattered multi-panel matte canvas awning overhanging front counter
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var panel_a := ProceduralMeshLib.create_chamfered_deck(1.75, 0.06, 2.1, 0.02)
	var panel_b := ProceduralMeshLib.create_chamfered_deck(1.65, 0.06, 2.0, 0.02)
	var valance := ProceduralMeshLib.create_chamfered_deck(0.06, 0.34, 4.25, 0.01)
	st.append_from(panel_a, 0, Transform3D(Basis(Vector3.FORWARD, 0.36), Vector3(-2.15, 2.24, -1.08)))
	st.append_from(panel_b, 0, Transform3D(Basis(Vector3.FORWARD, 0.42), Vector3(-2.12, 2.20, 1.08)))
	st.append_from(valance, 0, Transform3D(Basis(Vector3.FORWARD, 0.12), Vector3(-2.88, 1.78, 0.0)))
	return st.commit()


func _create_shop_tools_hoist_mesh() -> ArrayMesh:
	# Bare-steel engine repair hoist gantry, hanging chain/hook, wall tool rack & metal shelf parts
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var leg := ProceduralMeshLib.create_chamfered_deck(0.12, 2.15, 0.12, 0.03)
	var beam := ProceduralMeshLib.create_chamfered_deck(0.14, 0.16, 2.1, 0.03)
	var chain := ProceduralMeshLib.create_chamfered_deck(0.08, 0.72, 0.08, 0.02)
	var vice := ProceduralMeshLib.create_chamfered_deck(0.28, 0.24, 0.32, 0.05)
	var tool_bar := ProceduralMeshLib.create_chamfered_deck(0.10, 0.75, 1.65, 0.02)
	# Repair hoist frame standing in front-side bay
	st.append_from(leg, 0, Transform3D(Basis.IDENTITY, Vector3(-1.35, 1.08, -1.55)))
	st.append_from(leg, 0, Transform3D(Basis.IDENTITY, Vector3(-1.35, 1.08, 0.45)))
	st.append_from(beam, 0, Transform3D(Basis.IDENTITY, Vector3(-1.35, 2.12, -0.55)))
	st.append_from(chain, 0, Transform3D(Basis.IDENTITY, Vector3(-1.35, 1.68, -0.55)))
	# Workbench vice & back-wall tool rack
	st.append_from(vice, 0, Transform3D(Basis.IDENTITY, Vector3(-0.55, 0.94, 0.85)))
	st.append_from(tool_bar, 0, Transform3D(Basis.IDENTITY, Vector3(1.05, 1.62, -0.65)))
	return st.commit()


func _create_shop_shack_body_mesh() -> ArrayMesh:
	# Archetype 3: Two-Story Shack with lower recessed shop + offset cantilevered upper loft + side ladder
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var lower_back := ProceduralMeshLib.create_chamfered_deck(0.28, 2.35, 4.0, 0.06)
	var lower_side := ProceduralMeshLib.create_chamfered_deck(2.6, 2.35, 0.24, 0.06)
	var counter := ProceduralMeshLib.create_chamfered_deck(0.75, 0.96, 2.4, 0.06)
	var upper_loft := ProceduralMeshLib.create_chamfered_deck(3.1, 2.05, 3.5, 0.10)
	var ladder_rail := ProceduralMeshLib.create_chamfered_deck(0.10, 2.8, 0.10, 0.02)
	st.append_from(lower_back, 0, Transform3D(Basis.IDENTITY, Vector3(1.25, 1.18, 0.0)))
	st.append_from(lower_side, 0, Transform3D(Basis.IDENTITY, Vector3(0.05, 1.18, -1.88)))
	st.append_from(lower_side, 0, Transform3D(Basis.IDENTITY, Vector3(0.05, 1.18, 1.88)))
	st.append_from(counter, 0, Transform3D(Basis.IDENTITY, Vector3(-1.15, 0.48, -0.55)))
	st.append_from(upper_loft, 0, Transform3D(Basis(Vector3.UP, 0.06), Vector3(-0.25, 3.42, 0.35)))
	st.append_from(ladder_rail, 0, Transform3D(Basis.IDENTITY, Vector3(-1.35, 1.40, 1.98)))
	st.append_from(ladder_rail, 0, Transform3D(Basis.IDENTITY, Vector3(-1.35, 1.40, 2.42)))
	return st.commit()


func _create_shop_shack_roof_mesh() -> ArrayMesh:
	# Pitched corrugated roof + rooftop condenser tank & vent pipes on Two-Story Shack
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var roof_a := ProceduralMeshLib.create_chamfered_deck(2.1, 0.14, 4.1, 0.04)
	var tank := CylinderMesh.new()
	tank.top_radius = 0.46
	tank.bottom_radius = 0.46
	tank.height = 1.15
	tank.radial_segments = 8
	var t_arr := ArrayMesh.new()
	var tst := SurfaceTool.new()
	tst.create_from(tank, 0)
	tst.commit(t_arr)
	var pipe := ProceduralMeshLib.create_chamfered_deck(0.22, 1.35, 0.22, 0.04)
	st.append_from(roof_a, 0, Transform3D(Basis(Vector3.FORWARD, 0.26), Vector3(-1.05, 4.62, 0.35)))
	st.append_from(roof_a, 0, Transform3D(Basis(Vector3.FORWARD, -0.26), Vector3(0.65, 4.62, 0.35)))
	st.append_from(t_arr, 0, Transform3D(Basis.IDENTITY, Vector3(0.55, 5.15, -0.85)))
	st.append_from(pipe, 0, Transform3D(Basis.IDENTITY, Vector3(-0.45, 5.10, 1.35)))
	return st.commit()


func _create_shop_interior_workbench_mesh() -> ArrayMesh:
	# Interior workbench, rear stocked shelf, tool rack, and stacked counter crates/drums
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var bench := ProceduralMeshLib.create_chamfered_deck(0.85, 0.84, 2.4, 0.06)
	var shelf := ProceduralMeshLib.create_chamfered_deck(0.55, 2.1, 2.6, 0.05)
	var crate := ProceduralMeshLib.create_chamfered_deck(0.68, 0.62, 0.72, 0.06)
	var drum := ProceduralMeshLib.create_chamfered_deck(0.54, 0.90, 0.54, 0.16)
	st.append_from(bench, 0, Transform3D(Basis.IDENTITY, Vector3(-0.45, 0.42, 0.25)))
	st.append_from(shelf, 0, Transform3D(Basis.IDENTITY, Vector3(0.95, 1.05, 0.0)))
	st.append_from(crate, 0, Transform3D(Basis(Vector3.UP, 0.22), Vector3(-2.15, 0.31, 1.55)))
	st.append_from(crate, 0, Transform3D(Basis(Vector3.UP, -0.30), Vector3(-2.10, 0.88, 1.52)))
	st.append_from(drum, 0, Transform3D(Basis.IDENTITY, Vector3(-2.15, 0.45, -1.65)))
	return st.commit()


func _create_open_container_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var floor_p := ProceduralMeshLib.create_chamfered_deck(4.8, 0.22, 2.45, 0.08)
	var roof_p := ProceduralMeshLib.create_chamfered_deck(4.9, 0.24, 2.55, 0.08)
	var back_p := ProceduralMeshLib.create_chamfered_deck(0.22, 2.25, 2.45, 0.08)
	var side_p := ProceduralMeshLib.create_chamfered_deck(4.8, 2.25, 0.18, 0.06)
	var door_p := ProceduralMeshLib.create_chamfered_deck(1.18, 2.15, 0.14, 0.05)
	var shelf := ProceduralMeshLib.create_chamfered_deck(3.6, 0.12, 0.75, 0.03)
	var crate := ProceduralMeshLib.create_chamfered_deck(0.65, 0.58, 0.65, 0.05)
	st.append_from(floor_p, 0, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.11, 0.0)))
	st.append_from(roof_p, 0, Transform3D(Basis.IDENTITY, Vector3(0.0, 2.38, 0.0)))
	st.append_from(back_p, 0, Transform3D(Basis.IDENTITY, Vector3(2.30, 1.24, 0.0)))
	st.append_from(side_p, 0, Transform3D(Basis.IDENTITY, Vector3(0.0, 1.24, -1.16)))
	st.append_from(side_p, 0, Transform3D(Basis.IDENTITY, Vector3(0.0, 1.24, 1.16)))
	st.append_from(shelf, 0, Transform3D(Basis.IDENTITY, Vector3(0.25, 1.15, 0.65)))
	st.append_from(crate, 0, Transform3D(Basis.IDENTITY, Vector3(-0.85, 0.52, -0.45)))
	st.append_from(crate, 0, Transform3D(Basis(Vector3.UP, 0.25), Vector3(0.15, 1.48, 0.65)))
	st.append_from(door_p, 0, Transform3D(Basis(Vector3.UP, 0.88), Vector3(-2.72, 1.20, -1.52)))
	st.append_from(door_p, 0, Transform3D(Basis(Vector3.UP, -0.72), Vector3(-2.75, 1.20, 1.48)))
	return st.commit()


func _create_pump_machinery_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Finned industrial generator + twin fuel/coolant tanks + gauge dome + pipe manifolds
	var skid := ProceduralMeshLib.create_chamfered_deck(3.0, 0.42, 3.4, 0.12)
	var gen_body := ProceduralMeshLib.create_chamfered_deck(1.45, 1.25, 2.2, 0.12)
	var fin := ProceduralMeshLib.create_chamfered_deck(1.62, 1.12, 0.12, 0.02)
	var tank := HumanoidMeshBuilder.build_loft([
		{"y": 0.0, "rx": 0.55, "rz": 0.55},
		{"y": 1.65, "rx": 0.54, "rz": 0.54},
		{"y": 1.92, "rx": 0.28, "rz": 0.28},
	], 10, true, true)
	var pipe_v := ProceduralMeshLib.create_chamfered_deck(0.24, 2.35, 0.24, 0.06)
	var pipe_h := ProceduralMeshLib.create_chamfered_deck(1.85, 0.24, 0.24, 0.06)
	st.append_from(skid, 0, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.21, 0.0)))
	st.append_from(gen_body, 0, Transform3D(Basis.IDENTITY, Vector3(-0.38, 1.02, 0.15)))
	for fz: float in [-0.75, -0.35, 0.05, 0.45, 0.85]:
		st.append_from(fin, 0, Transform3D(Basis.IDENTITY, Vector3(-0.38, 1.05, fz)))
	st.append_from(tank, 0, Transform3D(Basis.IDENTITY, Vector3(0.75, 0.40, -0.75)))
	st.append_from(tank, 0, Transform3D(Basis.IDENTITY, Vector3(0.75, 0.40, 0.65)))
	for pz: float in [-0.55, 0.25, 0.95]:
		st.append_from(pipe_v, 0, Transform3D(Basis.IDENTITY, Vector3(-0.95, 1.45, pz)))
		st.append_from(pipe_h, 0, Transform3D(Basis.IDENTITY, Vector3(-0.15, 2.45, pz)))
	return st.commit()


func _create_dense_scrap_heap_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Layered scrap pile: stacked tires/rims, bent I-beams, wavy corrugated sheets, crushed oil drums
	var tire_cyl := CylinderMesh.new()
	tire_cyl.top_radius = 0.48
	tire_cyl.bottom_radius = 0.48
	tire_cyl.height = 0.28
	tire_cyl.radial_segments = 10
	var t_arr := ArrayMesh.new()
	var tst := SurfaceTool.new()
	tst.create_from(tire_cyl, 0)
	tst.commit(t_arr)

	var sheet := ProceduralMeshLib.create_chamfered_deck(1.75, 0.10, 2.1, 0.03)
	var beam := ProceduralMeshLib.create_chamfered_deck(0.24, 2.65, 0.30, 0.05)
	var drum := ProceduralMeshLib.create_chamfered_deck(0.62, 0.96, 0.62, 0.16)
	var plate := ProceduralMeshLib.create_chamfered_deck(1.35, 0.48, 1.55, 0.14)

	st.append_from(plate, 0, Transform3D(Basis(Vector3.UP, 0.25), Vector3(0.0, 0.24, 0.0)))
	st.append_from(t_arr, 0, Transform3D(Basis.IDENTITY, Vector3(-0.95, 0.14, 0.85)))
	st.append_from(t_arr, 0, Transform3D(Basis(Vector3.FORWARD, 0.22), Vector3(-0.88, 0.42, 0.82)))
	st.append_from(t_arr, 0, Transform3D(Basis(Vector3.RIGHT, 0.95), Vector3(0.85, 0.42, 0.95)))
	st.append_from(drum, 0, Transform3D(Basis(Vector3.FORWARD, 1.15), Vector3(1.10, 0.38, -0.75)))
	st.append_from(drum, 0, Transform3D(Basis(Vector3.RIGHT, 0.18), Vector3(-0.65, 0.55, -0.95)))
	st.append_from(sheet, 0, Transform3D(Basis(Vector3.RIGHT, 0.42).rotated(Vector3.UP, 0.30), Vector3(-0.15, 0.82, 0.15)))
	st.append_from(sheet, 0, Transform3D(Basis(Vector3.FORWARD, -0.48).rotated(Vector3.UP, -0.25), Vector3(0.45, 0.78, -0.25)))
	st.append_from(beam, 0, Transform3D(Basis(Vector3.FORWARD, 0.68).rotated(Vector3.UP, 0.45), Vector3(0.35, 1.38, 0.20)))
	st.append_from(beam, 0, Transform3D(Basis(Vector3.RIGHT, -0.58).rotated(Vector3.UP, -0.3), Vector3(-0.55, 1.22, -0.45)))
	return st.commit()


func _create_ped_cloth_mesh(arch: int) -> ArrayMesh:
	# 3 distinct ~1.75m cyberpunk character archetypes (clothing layer):
	# 0 = Cyber-Mechanic (bent-forward work apron + trousers)
	# 1 = Scrap Scavenger (hooded poncho coat + striding cargo pants)
	# 2 = Armored Vendor (tactical vest + utility trousers)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var leg := HumanoidMeshBuilder.build_loft([
		{"y": 0.0, "rx": 0.08, "rz": 0.10},
		{"y": 0.44, "rx": 0.09, "rz": 0.10},
		{"y": 0.86, "rx": 0.11, "rz": 0.11},
	], 7, true, true)
	if arch == 0:
		# Cyber-Mechanic: bent-forward working torso + heavy tool apron
		st.append_from(leg, 0, Transform3D(Basis.IDENTITY, Vector3(-0.11, 0.0, 0.0)))
		st.append_from(leg, 0, Transform3D(Basis.IDENTITY, Vector3(0.11, 0.0, 0.0)))
		var torso := HumanoidMeshBuilder.build_loft([
			{"y": 0.80, "rx": 0.19, "rz": 0.14},
			{"y": 1.16, "rx": 0.23, "rz": 0.16},
			{"y": 1.44, "rx": 0.24, "rz": 0.15},
		], 8, true, true)
		var apron := ProceduralMeshLib.create_chamfered_deck(0.36, 0.68, 0.08, 0.02)
		var lean := Basis(Vector3.RIGHT, 0.24)
		st.append_from(torso, 0, Transform3D(lean, Vector3(0.0, 0.0, 0.0)))
		st.append_from(apron, 0, Transform3D(lean, Vector3(0.0, 0.96, 0.19)))
	elif arch == 1:
		# Scrap Scavenger: striding legs + draped poncho coat + hood
		st.append_from(leg, 0, Transform3D(Basis(Vector3.RIGHT, 0.18), Vector3(-0.11, 0.0, 0.04)))
		st.append_from(leg, 0, Transform3D(Basis(Vector3.RIGHT, -0.18), Vector3(0.11, 0.0, -0.04)))
		var coat := HumanoidMeshBuilder.build_loft([
			{"y": 0.68, "rx": 0.28, "rz": 0.22},
			{"y": 1.05, "rx": 0.25, "rz": 0.19},
			{"y": 1.44, "rx": 0.26, "rz": 0.17},
			{"y": 1.54, "rx": 0.15, "rz": 0.14},
		], 8, true, true)
		var hood := HumanoidMeshBuilder.build_loft([
			{"y": 1.52, "rx": 0.15, "rz": 0.17},
			{"y": 1.72, "rx": 0.15, "rz": 0.17},
			{"y": 1.82, "rx": 0.08, "rz": 0.10},
		], 8, true, true)
		st.append_from(coat, 0, Transform3D.IDENTITY)
		st.append_from(hood, 0, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, -0.04)))
	else:
		# Armored Vendor: upright stance + padded tactical vest
		st.append_from(leg, 0, Transform3D(Basis.IDENTITY, Vector3(-0.12, 0.0, 0.0)))
		st.append_from(leg, 0, Transform3D(Basis.IDENTITY, Vector3(0.12, 0.0, 0.0)))
		var vest := HumanoidMeshBuilder.build_loft([
			{"y": 0.84, "rx": 0.20, "rz": 0.14},
			{"y": 1.18, "rx": 0.25, "rz": 0.18},
			{"y": 1.48, "rx": 0.26, "rz": 0.16},
			{"y": 1.56, "rx": 0.12, "rz": 0.11},
		], 8, true, true)
		st.append_from(vest, 0, Transform3D.IDENTITY)
	return st.commit()


func _create_ped_metal_mesh(arch: int) -> ArrayMesh:
	# Metallic prosthetic limbs, pauldrons, cyber-backpacks & carried salvage crate
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var arm_seg := ProceduralMeshLib.create_chamfered_deck(0.11, 0.42, 0.11, 0.03)
	var pauldron := ProceduralMeshLib.create_chamfered_deck(0.18, 0.16, 0.22, 0.05)
	var pack := ProceduralMeshLib.create_chamfered_deck(0.28, 0.46, 0.18, 0.05)
	if arch == 0:
		# Cyber-Mechanic: hydraulic right arm + wrench tool + welding helmet rim
		st.append_from(pauldron, 0, Transform3D(Basis.IDENTITY, Vector3(0.28, 1.38, 0.16)))
		st.append_from(arm_seg, 0, Transform3D(Basis(Vector3.RIGHT, -0.75), Vector3(0.26, 1.14, 0.34)))
		st.append_from(arm_seg, 0, Transform3D(Basis(Vector3.RIGHT, -0.60), Vector3(-0.26, 1.14, 0.30)))
		st.append_from(pack, 0, Transform3D(Basis(Vector3.RIGHT, 0.24), Vector3(0.0, 1.24, -0.02)))
	elif arch == 1:
		# Scrap Scavenger: prosthetic left shin + cyber-pack + carried metal salvage crate
		var shin := ProceduralMeshLib.create_chamfered_deck(0.09, 0.44, 0.09, 0.02)
		var crate := ProceduralMeshLib.create_chamfered_deck(0.38, 0.28, 0.32, 0.05)
		st.append_from(shin, 0, Transform3D(Basis(Vector3.RIGHT, 0.18), Vector3(-0.11, 0.24, 0.04)))
		st.append_from(pack, 0, Transform3D(Basis.IDENTITY, Vector3(0.0, 1.22, -0.22)))
		st.append_from(arm_seg, 0, Transform3D(Basis(Vector3.RIGHT, -0.85), Vector3(-0.24, 1.14, 0.24)))
		st.append_from(arm_seg, 0, Transform3D(Basis(Vector3.RIGHT, -0.85), Vector3(0.24, 1.14, 0.24)))
		st.append_from(crate, 0, Transform3D(Basis.IDENTITY, Vector3(0.0, 1.05, 0.36)))
	else:
		# Armored Vendor: dual pauldrons, bionic forearms, shin greaves
		st.append_from(pauldron, 0, Transform3D(Basis.IDENTITY, Vector3(-0.28, 1.44, 0.0)))
		st.append_from(pauldron, 0, Transform3D(Basis.IDENTITY, Vector3(0.28, 1.44, 0.0)))
		st.append_from(arm_seg, 0, Transform3D(Basis(Vector3.RIGHT, -0.35), Vector3(-0.28, 1.12, 0.12)))
		st.append_from(arm_seg, 0, Transform3D(Basis(Vector3.RIGHT, -0.55), Vector3(0.28, 1.14, 0.18)))
		var greave := ProceduralMeshLib.create_chamfered_deck(0.14, 0.40, 0.14, 0.03)
		st.append_from(greave, 0, Transform3D(Basis.IDENTITY, Vector3(-0.12, 0.24, 0.04)))
		st.append_from(greave, 0, Transform3D(Basis.IDENTITY, Vector3(0.12, 0.24, 0.04)))
	return st.commit()


func _create_ped_accent_mesh(arch: int) -> ArrayMesh:
	# Head/skin + glowing cyber-visor slit via vertex colors in one batch
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var head := HumanoidMeshBuilder.build_loft([
		{"y": 1.52, "rx": 0.10, "rz": 0.11},
		{"y": 1.66, "rx": 0.11, "rz": 0.12},
		{"y": 1.77, "rx": 0.08, "rz": 0.09},
	], 8, true, true)
	var visor := ProceduralMeshLib.create_chamfered_deck(0.18, 0.055, 0.08, 0.01)
	var hand := ProceduralMeshLib.create_chamfered_deck(0.08, 0.08, 0.10, 0.02)

	var skin_col := Color(0.56, 0.39, 0.30)
	var visor_col := Color(1.45, 0.85, 0.24) if arch != 1 else Color(0.28, 1.35, 1.45)
	var head_xf := Transform3D(Basis.IDENTITY, Vector3(0.0, -0.06, 0.18)) if arch == 0 else Transform3D.IDENTITY
	_append_colored_mesh(st, head, head_xf, skin_col)
	var visor_pos: Vector3 = Vector3(0.0, 1.60, 0.28) if arch == 0 else Vector3(0.0, 1.66, 0.10)
	_append_colored_mesh(st, visor, Transform3D(Basis.IDENTITY, visor_pos), visor_col)
	if arch != 0:
		_append_colored_mesh(st, hand, Transform3D(Basis.IDENTITY, Vector3(-0.26, 1.00, 0.32)), skin_col)
		_append_colored_mesh(st, hand, Transform3D(Basis.IDENTITY, Vector3(0.26, 1.00, 0.32)), skin_col)
	return st.commit()


func _append_colored_mesh(st: SurfaceTool, src: ArrayMesh, xform: Transform3D, col: Color) -> void:
	var n_basis: Basis = xform.basis.inverse().transposed()
	for s_idx in range(src.get_surface_count()):
		var arrays: Array = src.surface_get_arrays(s_idx)
		var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var norms: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		var raw_idx: Variant = arrays[Mesh.ARRAY_INDEX]
		if raw_idx is PackedInt32Array:
			var idx_arr: PackedInt32Array = raw_idx
			for k in range(idx_arr.size()):
				var vi: int = idx_arr[k]
				st.set_color(col)
				if vi < norms.size():
					st.set_normal((n_basis * norms[vi]).normalized())
				st.add_vertex(xform * verts[vi])
		else:
			for vi in range(verts.size()):
				st.set_color(col)
				if vi < norms.size():
					st.set_normal((n_basis * norms[vi]).normalized())
				st.add_vertex(xform * verts[vi])
