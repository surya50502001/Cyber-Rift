class_name NeonDistrictCircuitBuilder
extends Node3D
## Builds the 3-Lap Sunset Neon District Circuit around TrackSpline in 7 intentionally paced sections:
##   Section 1 (0.00-0.13): High-speed straight — sunset launch, mech portal, speed pads, crates, coins, cargo weave
##   Section 2 (0.13-0.28): Laser obstacle corridor — Laser Gates + Mechanical Doors + Cargo Container bypass
##   Section 3 (0.28-0.42): Jump & gap sequence — Electric Floors + Collapsing Roads + Multi-Level Platform
##   Section 4 (0.42-0.56): Wall-running section — Wall-Run Panels left/right + blocked lower lane + elevated coins
##   Section 5 (0.56-0.72): Combat arena — wider sightlines + Rotating Energy Blades + Mystery Crates
##   Section 6 (0.72-0.86): Narrow hazard bridge — Crushing Pistons + Falling Structures with danger reticles
##   Section 7 (0.86-1.00): Final high-speed shortcut — Multi-Level launch ramp + speed pads + Laser Gate/Door sprint

const SHADER_WET_ROAD: Shader = preload("res://shaders/npr/npr_wet_highway.gdshader")
const SHADER_HOLO: Shader = preload("res://shaders/npr/npr_hologram.gdshader")
const SHADER_BILLBOARD: Shader = preload("res://shaders/npr/npr_animated_billboard.gdshader")

@export var spline_path: NodePath = NodePath("../TrackSpline")
@export var road_width: float = 16.5

var _spline: TrackSpline = null
var _crate_mesh: ArrayMesh = null
var _crate_bands_mesh: ArrayMesh = null
var _coin_mesh: ArrayMesh = null
var _speed_pad_mesh: ArrayMesh = null
var _speed_pad_shape: BoxShape3D = null
var _crate_col_shape: SphereShape3D = null
var _coin_col_shape: SphereShape3D = null

var _mat_wet_road: ShaderMaterial
var _mat_rail_metal: ShaderMaterial
var _mat_neon_orange: ShaderMaterial
var _mat_neon_pink: ShaderMaterial
var _mat_neon_cyan: ShaderMaterial
var _mat_neon_gold: ShaderMaterial
var _mat_portal_mech: ShaderMaterial
var _mat_holo_portal: ShaderMaterial
var _mat_billboard_logo: ShaderMaterial
var _mat_billboard_holo: ShaderMaterial
var _mat_crate_gold: ShaderMaterial


func _ready() -> void:
	_spline = get_node_or_null(spline_path) as TrackSpline
	if _spline == null:
		_spline = TrackSpline.new()
		add_child(_spline)

	_init_materials()
	_crate_mesh = ProceduralMeshLib.create_mystery_crate_mesh(1.45)
	_crate_bands_mesh = ProceduralMeshLib.create_crate_bands_mesh(1.45)
	_coin_mesh = ProceduralMeshLib.create_lightning_coin_mesh(0.46, 0.14)
	_speed_pad_mesh = ProceduralMeshLib.create_chamfered_deck(3.8, 0.14, 5.2, 0.12)
	_speed_pad_shape = BoxShape3D.new()
	_speed_pad_shape.size = Vector3(3.8, 0.6, 5.2)
	_crate_col_shape = SphereShape3D.new()
	_crate_col_shape.radius = 1.25
	_coin_col_shape = SphereShape3D.new()
	_coin_col_shape.radius = 0.95

	_build_main_loop_highway()
	_build_zone_edge_damage()
	_build_showcase_edge_and_rail_wear()
	_build_circular_portals_and_billboards()
	_build_all_seven_track_sections()


func _init_materials() -> void:
	_mat_wet_road = ShaderMaterial.new()
	_mat_wet_road.shader = SHADER_WET_ROAD
	_mat_wet_road.set_shader_parameter("track_half_width", road_width * 0.5)
	_mat_wet_road.set_shader_parameter("loop_length", _spline.loop_length)

	_mat_rail_metal = HumanoidMeshBuilder.make_npr_material(
		Color(0.18, 0.20, 0.32), Color(1.0, 0.56, 0.24), 0.65, 0.28, Color.BLACK, 0.0, 0.14
	)
	_mat_neon_orange = HumanoidMeshBuilder.make_npr_material(
		Color(1.0, 0.64, 0.16), Color(1.0, 0.9, 0.5), 0.25, 0.2, Color(1.0, 0.58, 0.12), 1.15, 0.0
	)
	_mat_neon_pink = HumanoidMeshBuilder.make_npr_material(
		Color(1.0, 0.22, 0.72), Color(1.0, 0.75, 0.92), 0.25, 0.2, Color(1.0, 0.20, 0.68), 1.10, 0.0
	)
	_mat_neon_cyan = HumanoidMeshBuilder.make_npr_material(
		Color(0.12, 0.94, 1.0), Color(0.8, 1.0, 1.0), 0.25, 0.2, Color(0.10, 0.92, 1.0), 1.15, 0.0
	)
	_mat_neon_gold = HumanoidMeshBuilder.make_npr_material(
		Color(1.0, 0.84, 0.18), Color(1.0, 0.98, 0.75), 0.45, 0.18, Color(1.0, 0.80, 0.14), 1.25, 0.0
	)
	_mat_portal_mech = HumanoidMeshBuilder.make_npr_material(
		Color(0.22, 0.26, 0.42), Color(0.18, 0.94, 1.0), 0.60, 0.38, Color(1.0, 0.55, 0.18), 0.12, 0.16
	)
	_mat_crate_gold = HumanoidMeshBuilder.make_npr_material(
		Color(0.14, 0.16, 0.22), Color(0.42, 0.48, 0.60), 0.55, 0.42, Color.BLACK, 0.0, 0.16
	)

	_mat_holo_portal = ShaderMaterial.new()
	_mat_holo_portal.shader = SHADER_HOLO
	_mat_holo_portal.set_shader_parameter("holo_color", Color(0.18, 0.92, 1.0, 1.0))
	_mat_holo_portal.set_shader_parameter("alpha_base", 0.28)

	_mat_billboard_logo = _make_billboard_mat("res://assets/textures/billboards/cyber_rift_neon.jpg", Color(1.0, 0.24, 0.74))
	_mat_billboard_holo = _make_billboard_mat("res://assets/textures/billboards/holo_cyborg_ad.jpg", Color(0.15, 0.94, 1.0))


func _make_billboard_mat(tex_path: String, border_col: Color) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = SHADER_BILLBOARD
	m.set_shader_parameter("border_neon", border_col)
	if ResourceLoader.exists(tex_path):
		var tex := load(tex_path) as Texture2D
		if tex != null:
			m.set_shader_parameter("billboard_tex", tex)
			m.set_shader_parameter("use_texture", 1.0)
			return m
	m.set_shader_parameter("use_texture", 0.0)
	return m


func _build_main_loop_highway() -> void:
	var road_body := StaticBody3D.new()
	road_body.name = "MainHighwayLoop"
	add_child(road_body)

	var road_mesh := ProceduralMeshLib.create_ribbon_road_along_curve(_spline, road_width, 1.45, 200)
	var road_mi := MeshInstance3D.new()
	road_mi.mesh = road_mesh
	road_mi.material_override = _mat_wet_road
	road_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	road_body.add_child(road_mi)

	var road_col := CollisionShape3D.new()
	road_col.shape = road_mesh.create_trimesh_shape()
	road_body.add_child(road_col)

	# Left & Right Low Metallic Neon Guardrails with glowing Orange & Pink LED strips
	var rail_x: float = road_width * 0.5 - 0.22
	for side in [-1.0, 1.0]:
		var s_f: float = float(side)
		var rail_mesh := ProceduralMeshLib.create_ribbon_guardrail(_spline, s_f * rail_x, 0.52, 0.92, 200)
		var rail_mi := MeshInstance3D.new()
		rail_mi.mesh = rail_mesh
		rail_mi.material_override = _mat_rail_metal
		rail_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		road_body.add_child(rail_mi)

		var rail_col := CollisionShape3D.new()
		rail_col.shape = rail_mesh.create_trimesh_shape()
		road_body.add_child(rail_col)

		var strip_mesh := ProceduralMeshLib.create_ribbon_guardrail(_spline, s_f * (rail_x - s_f * 0.22), 0.14, 0.34, 200)
		var strip_mi := MeshInstance3D.new()
		strip_mi.mesh = strip_mesh
		strip_mi.material_override = _mat_neon_orange if s_f < 0.0 else _mat_neon_pink
		strip_mi.position.y = 0.35
		strip_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		road_body.add_child(strip_mi)


func _build_zone_edge_damage() -> void:
	# Batched exposed metallic shoulder plates & bent outer guardrail brackets in Zone B/C (0.34..1.00).
	# Strictly outside the 16.5m driving surface (|lateral| >= 8.48) so collision & driving stay 100% flat/predictable.
	var avoid_fracs: Array = [0.048, 0.062, 0.082, 0.135, 0.205, 0.282, 0.350, 0.425, 0.562, 0.625, 0.660, 0.725, 0.905, 0.985]
	var rng := RandomNumberGenerator.new()
	rng.seed = 4077

	var plate_xforms: Array[Transform3D] = []
	var bracket_xforms: Array[Transform3D] = []

	var samples: int = 110
	for i in range(samples):
		var frac: float = lerpf(0.345, 0.965, float(i) / float(samples - 1))
		var near_portal: bool = false
		for af in avoid_fracs:
			if absf(frac - float(af)) < 0.015:
				near_portal = true
				break
		if near_portal:
			continue

		var f: Dictionary = _spline.sample_track(frac * _spline.loop_length)
		var base_basis := Basis.looking_at(f["forward"], f["up"])
		var is_battle: bool = frac >= 0.67

		for side_val in [-1.0, 1.0]:
			var s: float = float(side_val)
			# Exposed metallic shoulder plates along outer hull lip (|x| = 8.56)
			if rng.randf() < (0.58 if is_battle else 0.42):
				var p_pos: Vector3 = f["pos"] + f["right"] * (s * (road_width * 0.5 + 0.31)) + f["up"] * -0.14
				var p_basis: Basis = base_basis * Basis(Vector3.UP, rng.randf_range(-0.04, 0.04))
				plate_xforms.append(Transform3D(p_basis, p_pos))

			# Bent/damaged outer guardrail brackets & armor ribs (|x| = 8.48, outside 8.29 rail outer face)
			if rng.randf() < (0.65 if is_battle else 0.38):
				var b_pos: Vector3 = f["pos"] + f["right"] * (s * (road_width * 0.5 + 0.23)) + f["up"] * 0.36
				var tilt_z: float = s * rng.randf_range(0.08, 0.28 if is_battle else 0.16)
				var tilt_x: float = rng.randf_range(-0.18, 0.18)
				var b_basis: Basis = base_basis * Basis.from_euler(Vector3(tilt_x, 0.0, tilt_z))
				bracket_xforms.append(Transform3D(b_basis, b_pos))

	if not plate_xforms.is_empty():
		var plate_mm := MultiMesh.new()
		plate_mm.transform_format = MultiMesh.TRANSFORM_3D
		plate_mm.mesh = ProceduralMeshLib.create_chamfered_deck(0.92, 0.34, 4.2, 0.12)
		plate_mm.instance_count = plate_xforms.size()
		for j in range(plate_xforms.size()):
			plate_mm.set_instance_transform(j, plate_xforms[j])
		var plate_mmi := MultiMeshInstance3D.new()
		plate_mmi.name = "ZoneEdgeShoulderPlates"
		plate_mmi.multimesh = plate_mm
		plate_mmi.material_override = _mat_portal_mech
		plate_mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		plate_mmi.visibility_range_end = 180.0
		add_child(plate_mmi)

	if not bracket_xforms.is_empty():
		var brk_mm := MultiMesh.new()
		brk_mm.transform_format = MultiMesh.TRANSFORM_3D
		brk_mm.mesh = ProceduralMeshLib.create_chamfered_deck(0.36, 0.96, 1.15, 0.10)
		brk_mm.instance_count = bracket_xforms.size()
		for j in range(bracket_xforms.size()):
			brk_mm.set_instance_transform(j, bracket_xforms[j])
		var brk_mmi := MultiMeshInstance3D.new()
		brk_mmi.name = "ZoneEdgeBentBrackets"
		brk_mmi.multimesh = brk_mm
		brk_mmi.material_override = _mat_rail_metal
		brk_mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		brk_mmi.visibility_range_end = 170.0
		add_child(brk_mmi)


func _build_showcase_edge_and_rail_wear() -> void:
	# Irregular damaged outer edge slabs & rusted guardrail armor patches in Scrap Showcase (0.415..0.565).
	# Breaks up the uniform guardrail LED glow and adds weathered 2040-2070 edge slabs outside |lateral| >= 8.15m.
	var rng := RandomNumberGenerator.new()
	rng.seed = 2067
	var rail_patch_xforms: Array[Transform3D] = []
	var edge_slab_xforms: Array[Transform3D] = []

	var mat_rust := HumanoidMeshBuilder.make_npr_material(
		Color(0.24, 0.14, 0.10), Color(0.45, 0.28, 0.18), 0.72, 0.35, Color.BLACK, 0.0, 0.25
	)

	var samples: int = 38
	for i in range(samples):
		var frac: float = lerpf(0.416, 0.564, float(i) / float(samples - 1))
		if absf(frac - 0.425) < 0.012 or absf(frac - 0.562) < 0.012:
			continue

		var f: Dictionary = _spline.sample_track(frac * _spline.loop_length)
		var base_basis := Basis.looking_at(f["forward"], f["up"])

		for side_val in [-1.0, 1.0]:
			var s: float = float(side_val)
			# Respect WallRunRight (0.448, +1) and WallRunLeft (0.508, -1)
			if s > 0.0 and absf(frac - 0.448) < 0.018:
				continue
			if s < 0.0 and absf(frac - 0.508) < 0.018:
				continue

			# Rusted guardrail armor patches covering/breaking up the uniform LED strip
			if rng.randf() < 0.86:
				var r_pos: Vector3 = f["pos"] + f["right"] * (s * (road_width * 0.5 - 0.18)) + f["up"] * 0.50
				var r_basis: Basis = base_basis * Basis.from_euler(Vector3(rng.randf_range(-0.04, 0.04), rng.randf_range(-0.03, 0.03), s * rng.randf_range(-0.06, 0.08)))
				rail_patch_xforms.append(Transform3D(r_basis, r_pos))

			# Irregular outer edge slabs / weathered steel plates (|lateral| = 8.70)
			if rng.randf() < 0.68:
				var e_pos: Vector3 = f["pos"] + f["right"] * (s * (road_width * 0.5 + 0.45)) + f["up"] * rng.randf_range(-0.10, -0.02)
				var e_basis: Basis = base_basis * Basis.from_euler(Vector3(rng.randf_range(-0.08, 0.08), rng.randf_range(-0.10, 0.10), s * rng.randf_range(-0.14, 0.08)))
				edge_slab_xforms.append(Transform3D(e_basis, e_pos))

	if not rail_patch_xforms.is_empty():
		var rp_mm := MultiMesh.new()
		rp_mm.transform_format = MultiMesh.TRANSFORM_3D
		rp_mm.mesh = ProceduralMeshLib.create_chamfered_deck(0.58, 0.62, 2.8, 0.12)
		rp_mm.instance_count = rail_patch_xforms.size()
		for j in range(rail_patch_xforms.size()):
			rp_mm.set_instance_transform(j, rail_patch_xforms[j])
		var rp_mmi := MultiMeshInstance3D.new()
		rp_mmi.name = "ShowcaseRailArmorPatches"
		rp_mmi.multimesh = rp_mm
		rp_mmi.material_override = mat_rust
		rp_mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		rp_mmi.visibility_range_end = 180.0
		add_child(rp_mmi)

	if not edge_slab_xforms.is_empty():
		var es_mm := MultiMesh.new()
		es_mm.transform_format = MultiMesh.TRANSFORM_3D
		es_mm.mesh = ProceduralMeshLib.create_chamfered_deck(1.15, 0.26, 3.4, 0.10)
		es_mm.instance_count = edge_slab_xforms.size()
		for j in range(edge_slab_xforms.size()):
			es_mm.set_instance_transform(j, edge_slab_xforms[j])
		var es_mmi := MultiMeshInstance3D.new()
		es_mmi.name = "ShowcaseDamagedEdgeSlabs"
		es_mmi.multimesh = es_mm
		es_mmi.material_override = _mat_rail_metal
		es_mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		es_mmi.visibility_range_end = 180.0
		add_child(es_mmi)


func _build_circular_portals_and_billboards() -> void:
	var portal_mesh := ProceduralMeshLib.create_circular_mech_portal(road_width * 0.56, 1.25, 28)
	var inner_ring_mesh := ProceduralMeshLib.create_circular_mech_portal(road_width * 0.49, 0.32, 28)
	var stanchion_mesh := ProceduralMeshLib.create_mech_portal_stanchions(road_width)

	# 7 Circular Mech Ring Portals marking section transitions & Finish Portal (0.985)
	var portal_fracs: Array = [0.082, 0.135, 0.282, 0.425, 0.562, 0.725, 0.985]
	for idx in range(portal_fracs.size()):
		var dist: float = float(portal_fracs[idx]) * _spline.loop_length
		var f: Dictionary = _spline.sample_track(dist)
		var holder := Node3D.new()
		holder.name = "MechPortal_%d" % (idx + 1)
		holder.position = f["pos"]
		holder.basis = Basis.looking_at(f["forward"], Vector3.UP)
		add_child(holder)

		var outer_mi := MeshInstance3D.new()
		outer_mi.mesh = portal_mesh
		outer_mi.material_override = _mat_portal_mech
		outer_mi.visibility_range_end = 280.0
		outer_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		holder.add_child(outer_mi)

		var inner_mi := MeshInstance3D.new()
		inner_mi.mesh = inner_ring_mesh
		inner_mi.material_override = _mat_neon_gold if (idx == 0 or idx == portal_fracs.size() - 1) else (_mat_neon_cyan if idx % 2 == 1 else _mat_neon_orange)
		inner_mi.visibility_range_end = 280.0
		inner_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		holder.add_child(inner_mi)

		var stanchion_mi := MeshInstance3D.new()
		stanchion_mi.mesh = stanchion_mesh
		stanchion_mi.material_override = _mat_rail_metal
		stanchion_mi.visibility_range_end = 280.0
		holder.add_child(stanchion_mi)

		# Camera collision on outer stanchions (|lateral| >= 8.4m, clear of 16.5m driving lane)
		var cam_body := StaticBody3D.new()
		cam_body.name = "PortalCameraCollider"
		cam_body.collision_layer = 1
		cam_body.collision_mask = 0
		holder.add_child(cam_body)
		var stan_box := BoxShape3D.new()
		stan_box.size = Vector3(2.2, 5.6, 3.8)
		for side_val in [-1.0, 1.0]:
			var s_col := CollisionShape3D.new()
			s_col.shape = stan_box
			s_col.position = Vector3(float(side_val) * (road_width * 0.5 + 1.25), 1.0, 0.0)
			cam_body.add_child(s_col)

	# Scenic Highway Billboards (kept outside roadway so they never obstruct obstacles or Wall-Run Panels)
	var billboard_spots: Array = [
		{"frac": 0.048, "side": 1.0, "is_logo": true, "cant": 0.55},
		{"frac": 0.062, "side": -1.0, "is_logo": false, "cant": -0.48},
		{"frac": 0.205, "side": 1.0, "is_logo": true, "cant": 0.35},
		{"frac": 0.350, "side": -1.0, "is_logo": false, "cant": -0.35},
		{"frac": 0.625, "side": -1.0, "is_logo": true, "cant": -0.45},
		{"frac": 0.660, "side": 1.0, "is_logo": false, "cant": 0.42},
		{"frac": 0.905, "side": 1.0, "is_logo": true, "cant": 0.45},
	]
	for b_info: Dictionary in billboard_spots:
		var dist: float = float(b_info["frac"]) * _spline.loop_length
		var side: float = float(b_info["side"])
		var is_logo: bool = bool(b_info["is_logo"])
		var cant: float = float(b_info.get("cant", 0.0))
		_spawn_scenic_billboard(dist, side, is_logo, cant)


func _spawn_scenic_billboard(dist: float, side: float, is_logo: bool, cant_rad: float = 0.0) -> void:
	var f: Dictionary = _spline.sample_track(dist)
	var lateral: float = (road_width * 0.5 + 5.2) * side
	var y_off: float = 5.6

	var root := Node3D.new()
	root.position = f["pos"] + f["right"] * lateral + Vector3(0.0, y_off, 0.0)
	root.basis = Basis.looking_at(f["forward"], Vector3.UP)
	add_child(root)

	var pivot := Node3D.new()
	pivot.rotation.y = (-PI * 0.5 if side > 0.0 else PI * 0.5) + cant_rad
	root.add_child(pivot)

	var quad := QuadMesh.new()
	quad.size = Vector2(15.5, 5.2) if is_logo else Vector2(11.5, 7.6)

	var face := MeshInstance3D.new()
	face.mesh = quad
	face.material_override = _mat_billboard_logo if is_logo else _mat_billboard_holo
	face.position = Vector3(0.0, 0.0, 0.24)
	face.visibility_range_end = 240.0
	face.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	pivot.add_child(face)

	var back := MeshInstance3D.new()
	back.mesh = ProceduralMeshLib.create_chamfered_deck(quad.size.x + 0.5, quad.size.y + 0.5, 0.45, 0.15)
	back.material_override = _mat_rail_metal
	back.visibility_range_end = 240.0
	pivot.add_child(back)

	# Camera collision on billboard frame (|lateral| >= 12.0m)
	var b_body := StaticBody3D.new()
	b_body.name = "BillboardCameraCollider"
	b_body.collision_layer = 1
	b_body.collision_mask = 0
	pivot.add_child(b_body)
	var b_col := CollisionShape3D.new()
	var b_box := BoxShape3D.new()
	b_box.size = Vector3(quad.size.x + 0.6, quad.size.y + 0.6, 0.8)
	b_col.shape = b_box
	b_body.add_child(b_col)


func _build_all_seven_track_sections() -> void:
	_build_section_1_high_speed_straight()
	_build_section_2_laser_corridor()
	_build_section_3_jump_and_gap()
	_build_section_4_wall_running()
	_build_section_5_combat_arena()
	_build_section_6_hazard_bridge()
	_build_section_7_final_shortcut()


## SECTION 1 (0.00 - 0.13): High-speed straight — sunset launch, speed pad, crates, coins, cargo weave
func _build_section_1_high_speed_straight() -> void:
	var sec := _make_section_node("Section1_HighSpeedStraight")

	# Launch speed pad & iconic start-straight Mystery Crates
	_spawn_speed_pad(sec, 0.030, 0.0, 0.06)
	_spawn_mystery_crate(sec, 0.022, -5.2)
	_spawn_mystery_crate(sec, 0.056, -2.0)

	# Curving Golden Lightning Coin arc leading through Portal #1 (0.082)
	for c in range(7):
		var frac: float = 0.032 + float(c) * 0.009
		var curve_lat: float = sin(float(c) * 0.55) * 3.2
		_spawn_rift_coin(sec, frac, curve_lat)

	# Angled Cargo Container lane-weave with wide 8m+ sightlines
	_place_obstacle(
		sec,
		CargoContainerObstacle.new().configure(4.0, 2.35, 7.2, -12.0, Color(1.0, 0.56, 0.12)),
		0.072, 4.2, 0.0, "Sec1_CargoRight"
	)
	_place_obstacle(
		sec,
		CargoContainerObstacle.new().configure(4.0, 2.35, 7.2, 12.0, Color(0.14, 0.92, 1.0)),
		0.106, -4.2, 0.0, "Sec1_CargoLeft"
	)


## SECTION 2 (0.13 - 0.28): Laser obstacle corridor — Laser Gates + Mechanical Doors + Cargo bypass
func _build_section_2_laser_corridor() -> void:
	var sec := _make_section_node("Section2_LaserCorridor")

	_spawn_speed_pad(sec, 0.140, 0.0, 0.06)

	# Full-width slide-under Laser Gate
	_place_obstacle(
		sec,
		LaserGateObstacle.new().configure(14.8, 1.18, 1.75, 0.0, 0.0),
		0.155, 0.0, 0.0, "Sec2_LaserGate1"
	)

	# Timed twin armored Mechanical Blast Doors
	_place_obstacle(
		sec,
		MechanicalDoorObstacle.new().configure(15.2, 4.6, 7.6, 4.6, 0.0),
		0.185, 0.0, 0.0, "Sec2_MechDoor1"
	)

	# Split lane: Cargo Container on left + pulsing Laser Gate on right
	_place_obstacle(
		sec,
		CargoContainerObstacle.new().configure(4.2, 2.35, 7.4, 8.0, Color(1.0, 0.28, 0.68)),
		0.215, -4.0, 0.0, "Sec2_CargoBypass"
	)
	_place_obstacle(
		sec,
		LaserGateObstacle.new().configure(8.2, 1.18, 1.75, 3.6, 0.5),
		0.218, 3.2, 0.0, "Sec2_LaserGatePulse"
	)

	# Second Mechanical Blast Door offset in phase
	_place_obstacle(
		sec,
		MechanicalDoorObstacle.new().configure(15.2, 4.6, 7.8, 4.4, 2.1),
		0.252, 0.0, 0.0, "Sec2_MechDoor2"
	)

	# Guiding coin line through the corridor center
	for c in range(6):
		var frac: float = 0.165 + float(c) * 0.014
		var lat: float = 0.0 if c != 3 else 3.2
		_spawn_rift_coin(sec, frac, lat)


## SECTION 3 (0.28 - 0.42): Jump & gap sequence — Electric Floors + Collapsing Roads + Multi-Level Platform
func _build_section_3_jump_and_gap() -> void:
	var sec := _make_section_node("Section3_JumpAndGap")

	_spawn_mystery_crate(sec, 0.288, -3.8)
	_spawn_mystery_crate(sec, 0.288, 3.8)

	# Staggered alternating-phase Electric Floors (jump over or weave)
	_place_obstacle(
		sec,
		ElectricFloorObstacle.new().configure(6.8, 5.8, 3.8, 0.0),
		0.298, -3.2, 0.0, "Sec3_ElectricLeft"
	)
	_place_obstacle(
		sec,
		ElectricFloorObstacle.new().configure(6.8, 5.8, 3.8, 1.9),
		0.305, 3.4, 0.0, "Sec3_ElectricRight"
	)

	# Collapsing Road deck panel in center lane
	_place_obstacle(
		sec,
		CollapsingRoadObstacle.new().configure(7.2, 6.5, 0.72, 3.2),
		0.335, 0.0, 0.0, "Sec3_CollapsingCenter"
	)

	# Vertical split: Elevated Multi-Level Catwalk on left vs. lower Collapsing Road on right
	_place_obstacle(
		sec,
		MultiLevelPlatformObstacle.new().configure(5.4, 11.0, 15.0, 3.4, true),
		0.368, -3.6, 0.0, "Sec3_MultiLevelCatwalk"
	)
	_place_obstacle(
		sec,
		CollapsingRoadObstacle.new().configure(6.4, 6.2, 0.75, 3.2),
		0.372, 3.4, 0.0, "Sec3_CollapsingLowerRight"
	)

	# Elevated coin line rewarding the upper catwalk route
	for c in range(5):
		var frac: float = 0.358 + float(c) * 0.0055
		_spawn_rift_coin(sec, frac, -3.6, 3.4 + 0.95)

	# Final Electric Floor jump before section exit
	_place_obstacle(
		sec,
		ElectricFloorObstacle.new().configure(8.4, 5.6, 3.6, 0.8),
		0.402, 0.0, 0.0, "Sec3_ElectricExit"
	)


## SECTION 4 (0.42 - 0.56): Wall-running section — Wall-Run Panels left/right + blocked lower lanes + vertical coins
func _build_section_4_wall_running() -> void:
	var sec := _make_section_node("Section4_WallRunning")

	var wall_lat: float = road_width * 0.5 - 0.55

	# Right Wall-Run Panel + lower lane hazards
	_place_obstacle(
		sec,
		WallRunPanelObstacle.new().configure(18.0, 4.8, 1.0, 0.55, 0.75),
		0.448, wall_lat, 0.0, "Sec4_WallRunRight"
	)
	_place_obstacle(
		sec,
		CargoContainerObstacle.new().configure(4.6, 2.35, 7.6, 6.0, Color(1.0, 0.52, 0.14)),
		0.452, 1.8, 0.0, "Sec4_LowerBlock1"
	)
	_place_obstacle(
		sec,
		ElectricFloorObstacle.new().configure(6.2, 6.0, 3.6, 0.0),
		0.452, -3.8, 0.0, "Sec4_LowerShock1"
	)
	for c in range(5):
		_spawn_rift_coin(sec, 0.436 + float(c) * 0.006, 6.0, 2.6)

	# Mid-section breather with Mystery Crate & speed pad
	_spawn_mystery_crate(sec, 0.480, 0.0)
	_spawn_speed_pad(sec, 0.486, 0.0, 0.06)

	# Left Wall-Run Panel + lower lane hazards
	_place_obstacle(
		sec,
		WallRunPanelObstacle.new().configure(18.0, 4.8, -1.0, 0.55, 0.75),
		0.508, -wall_lat, 0.0, "Sec4_WallRunLeft"
	)
	_place_obstacle(
		sec,
		CargoContainerObstacle.new().configure(4.6, 2.35, 7.6, -6.0, Color(0.16, 0.90, 1.0)),
		0.512, -2.2, 0.0, "Sec4_LowerBlock2"
	)
	_place_obstacle(
		sec,
		ElectricFloorObstacle.new().configure(6.2, 6.0, 3.6, 1.8),
		0.512, 3.6, 0.0, "Sec4_LowerShock2"
	)
	for c in range(5):
		_spawn_rift_coin(sec, 0.496 + float(c) * 0.006, -6.0, 2.6)


## SECTION 5 (0.56 - 0.72): Combat arena — wider sightlines + Rotating Energy Blades + Mystery Crates
func _build_section_5_combat_arena() -> void:
	var sec := _make_section_node("Section5_CombatArena")

	_spawn_speed_pad(sec, 0.574, 0.0, 0.06)
	_spawn_mystery_crate(sec, 0.585, -3.8)
	_spawn_mystery_crate(sec, 0.585, 3.8)

	# Central twin Rotating Energy Blades with wide combat flanks
	_place_obstacle(
		sec,
		RotatingBladesObstacle.new().configure(2, 4.6, 1.55, true, 1.15),
		0.608, 0.0, 0.0, "Sec5_BladesCenter"
	)

	# Offset triple Rotating Energy Blades on left + tactical Mystery Crate on open right lane
	_place_obstacle(
		sec,
		RotatingBladesObstacle.new().configure(3, 4.0, 1.45, false, 1.15),
		0.648, -3.2, 0.0, "Sec5_BladesLeft"
	)
	_spawn_mystery_crate(sec, 0.652, 4.4)

	# Final offset twin Rotating Energy Blades on right leaving left combat lane open
	_place_obstacle(
		sec,
		RotatingBladesObstacle.new().configure(2, 4.4, 1.65, true, 1.15),
		0.688, 2.8, 0.0, "Sec5_BladesRight"
	)

	# Curving coin ribbon weaving through open combat sightlines
	for c in range(7):
		var frac: float = 0.594 + float(c) * 0.015
		var lat: float = sin(float(c) * 0.95) * 4.5
		_spawn_rift_coin(sec, frac, lat)


## SECTION 6 (0.72 - 0.86): Narrow hazard bridge — Crushing Pistons + Falling Structures with danger reticles
func _build_section_6_hazard_bridge() -> void:
	var sec := _make_section_node("Section6_HazardBridge")

	# Staggered hydraulic Crushing Pistons (alternating phases for fair timing windows)
	_place_obstacle(
		sec,
		CrushingPistonObstacle.new().configure(4.8, 4.0, 4.8, 3.8, 0.0),
		0.746, -2.8, 0.0, "Sec6_PistonLeft"
	)
	_place_obstacle(
		sec,
		CrushingPistonObstacle.new().configure(4.8, 4.0, 4.8, 3.8, 1.9),
		0.768, 2.8, 0.0, "Sec6_PistonRight"
	)

	_spawn_mystery_crate(sec, 0.782, 0.0)

	# Suspended Falling Structures with rotating ground danger reticles
	_place_obstacle(
		sec,
		FallingStructureObstacle.new().configure(5.4, 4.8, 10.5, 4.4, 0.0),
		0.794, 0.0, 0.0, "Sec6_FallingCenter"
	)
	_place_obstacle(
		sec,
		FallingStructureObstacle.new().configure(5.0, 4.6, 10.5, 4.4, 2.2),
		0.818, -3.2, 0.0, "Sec6_FallingLeft"
	)

	# Final Crushing Piston before bridge exit
	_place_obstacle(
		sec,
		CrushingPistonObstacle.new().configure(4.8, 4.0, 4.8, 3.6, 0.9),
		0.840, 2.6, 0.0, "Sec6_PistonExit"
	)

	_spawn_speed_pad(sec, 0.854, 0.0, 0.06)


## SECTION 7 (0.86 - 1.00): Final high-speed shortcut — Multi-Level launch ramp + speed pads + final sprint
func _build_section_7_final_shortcut() -> void:
	var sec := _make_section_node("Section7_FinalShortcut")

	# Elevated launch ramp + upper catwalk shortcut
	_place_obstacle(
		sec,
		MultiLevelPlatformObstacle.new().configure(5.6, 12.0, 16.0, 3.6, true),
		0.884, -3.0, 0.0, "Sec7_ElevatedShortcut"
	)

	# Elevated Speed Boost Pad & coin arc atop the shortcut deck
	_spawn_speed_pad(sec, 0.886, -3.0, 3.66)
	for c in range(5):
		_spawn_rift_coin(sec, 0.872 + float(c) * 0.006, -3.0, 3.6 + 0.95)

	# Main-deck boost pad into the final sprint
	_spawn_speed_pad(sec, 0.916, 0.0, 0.06)

	# Final high-speed Laser Gate (slide under) -> Mechanical Door -> Finish Portal (0.985)
	_place_obstacle(
		sec,
		LaserGateObstacle.new().configure(14.8, 1.18, 1.75, 0.0, 0.0),
		0.930, 0.0, 0.0, "Sec7_FinalLaserGate"
	)
	_place_obstacle(
		sec,
		MechanicalDoorObstacle.new().configure(15.2, 4.6, 8.2, 4.2, 0.5),
		0.952, 0.0, 0.0, "Sec7_FinalMechDoor"
	)


func _make_section_node(sec_name: String) -> Node3D:
	var sec := Node3D.new()
	sec.name = sec_name
	add_child(sec)
	return sec


func _place_obstacle(parent_node: Node3D, obs: ObstacleBase, frac: float, lateral: float, y_offset: float, node_name: String) -> void:
	var f: Dictionary = _spline.sample_track(frac * _spline.loop_length)
	obs.name = node_name
	obs.position = f["pos"] + f["right"] * lateral + Vector3(0.0, y_offset, 0.0)
	obs.basis = Basis.looking_at(f["forward"], Vector3.UP)
	parent_node.add_child(obs)


func _spawn_speed_pad(parent_node: Node3D, frac: float, lateral: float, y_offset: float = 0.06) -> void:
	var f: Dictionary = _spline.sample_track(frac * _spline.loop_length)
	var pad := SpeedBoostPad.new()
	pad.position = f["pos"] + f["right"] * lateral + Vector3(0.0, y_offset, 0.0)
	pad.basis = Basis.looking_at(f["forward"], Vector3.UP)
	parent_node.add_child(pad)

	var p_mi := MeshInstance3D.new()
	p_mi.mesh = _speed_pad_mesh
	p_mi.material_override = _mat_neon_cyan
	p_mi.visibility_range_end = 140.0
	p_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	pad.add_child(p_mi)

	var p_col := CollisionShape3D.new()
	p_col.shape = _speed_pad_shape
	p_col.position.y = 0.25
	pad.add_child(p_col)


func _spawn_mystery_crate(parent_node: Node3D, frac: float, lateral: float) -> void:
	var f: Dictionary = _spline.sample_track(frac * _spline.loop_length)
	var crate := MysteryCrate.new()
	crate.position = f["pos"] + f["right"] * lateral + Vector3(0.0, 0.25, 0.0)
	crate.basis = Basis.looking_at(f["forward"], Vector3.UP)
	parent_node.add_child(crate)

	var vis := Node3D.new()
	crate.add_child(vis)
	crate.visual_root = vis

	var mi := MeshInstance3D.new()
	mi.mesh = _crate_mesh
	mi.material_override = _mat_crate_gold
	mi.visibility_range_end = 120.0
	vis.add_child(mi)

	var bands := MeshInstance3D.new()
	bands.mesh = _crate_bands_mesh
	bands.material_override = _mat_neon_orange
	bands.visibility_range_end = 120.0
	bands.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	vis.add_child(bands)

	var col := CollisionShape3D.new()
	col.shape = _crate_col_shape
	col.position.y = 0.75
	crate.add_child(col)


func _spawn_rift_coin(parent_node: Node3D, frac: float, lateral: float, y_offset: float = 0.95) -> void:
	var f: Dictionary = _spline.sample_track(frac * _spline.loop_length)
	var coin := RiftCoin.new()
	coin.position = f["pos"] + f["right"] * lateral + Vector3(0.0, y_offset, 0.0)
	coin.basis = Basis.looking_at(f["forward"], Vector3.UP)
	parent_node.add_child(coin)

	var vis := Node3D.new()
	coin.add_child(vis)
	coin.visual_root = vis

	var mi := MeshInstance3D.new()
	mi.mesh = _coin_mesh
	mi.material_override = _mat_neon_gold
	mi.visibility_range_end = 110.0
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	vis.add_child(mi)

	var col := CollisionShape3D.new()
	col.shape = _coin_col_shape
	coin.add_child(col)
