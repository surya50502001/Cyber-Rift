class_name NeonDistrictCircuitBuilder
extends Node3D
## Builds the 3-Lap Sunset Neon District Circuit around TrackSpline:
## - Wet-reflection glossy highway + low orange/pink neon guardrails
## - Iconic segmented Circular Mechanical Ring Portals
## - Animated CYBER RIFT & Hologram Runner billboards + Wall-Run billboard walls
## - Golden '?' Mystery Crates, curving arcs of Golden Lightning Rift Coins, and traps
## - Backlit sunset-violet skyscraper skyline

const SHADER_WET_ROAD: Shader = preload("res://shaders/npr/npr_wet_highway.gdshader")
const SHADER_ARCH: Shader = preload("res://shaders/npr/npr_architecture.gdshader")
const SHADER_HOLO: Shader = preload("res://shaders/npr/npr_hologram.gdshader")
const SHADER_BILLBOARD: Shader = preload("res://shaders/npr/npr_animated_billboard.gdshader")

@export var spline_path: NodePath = NodePath("../TrackSpline")
@export var road_width: float = 16.5

var _spline: TrackSpline = null

var _mat_wet_road: ShaderMaterial
var _mat_rail_metal: ShaderMaterial
var _mat_neon_orange: ShaderMaterial
var _mat_neon_pink: ShaderMaterial
var _mat_neon_cyan: ShaderMaterial
var _mat_neon_gold: ShaderMaterial
var _mat_portal_mech: ShaderMaterial
var _mat_holo_portal: ShaderMaterial
var _mat_holo_laser: ShaderMaterial
var _mat_tower_violet: ShaderMaterial
var _mat_tower_indigo: ShaderMaterial
var _mat_billboard_logo: ShaderMaterial
var _mat_billboard_holo: ShaderMaterial
var _mat_crate_gold: ShaderMaterial


func _ready() -> void:
	_spline = get_node_or_null(spline_path) as TrackSpline
	if _spline == null:
		_spline = TrackSpline.new()
		add_child(_spline)

	_init_materials()
	_build_main_loop_highway()
	_build_circular_portals_and_billboards()
	_build_crates_coins_and_hazards()
	_build_elevated_shortcut()
	_build_sunset_skyline()


func _init_materials() -> void:
	_mat_wet_road = ShaderMaterial.new()
	_mat_wet_road.shader = SHADER_WET_ROAD
	_mat_wet_road.set_shader_parameter("track_half_width", road_width * 0.5)

	_mat_rail_metal = HumanoidMeshBuilder.make_npr_material(
		Color(0.18, 0.20, 0.32), Color(1.0, 0.56, 0.24), 0.65, 0.28, Color.BLACK, 0.0, 0.14
	)
	_mat_neon_orange = HumanoidMeshBuilder.make_npr_material(
		Color(1.0, 0.64, 0.16), Color(1.0, 0.9, 0.5), 0.25, 0.2, Color(1.0, 0.58, 0.12), 2.6, 0.0
	)
	_mat_neon_pink = HumanoidMeshBuilder.make_npr_material(
		Color(1.0, 0.22, 0.72), Color(1.0, 0.75, 0.92), 0.25, 0.2, Color(1.0, 0.20, 0.68), 2.6, 0.0
	)
	_mat_neon_cyan = HumanoidMeshBuilder.make_npr_material(
		Color(0.12, 0.94, 1.0), Color(0.8, 1.0, 1.0), 0.25, 0.2, Color(0.10, 0.92, 1.0), 2.6, 0.0
	)
	_mat_neon_gold = HumanoidMeshBuilder.make_npr_material(
		Color(1.0, 0.84, 0.18), Color(1.0, 0.98, 0.75), 0.45, 0.18, Color(1.0, 0.80, 0.14), 2.5, 0.0
	)
	_mat_portal_mech = HumanoidMeshBuilder.make_npr_material(
		Color(0.22, 0.26, 0.42), Color(0.18, 0.94, 1.0), 0.60, 0.30, Color(1.0, 0.55, 0.18), 0.22, 0.16
	)
	_mat_crate_gold = HumanoidMeshBuilder.make_npr_material(
		Color(1.0, 0.76, 0.16), Color(1.0, 0.96, 0.55), 0.35, 0.20, Color(1.0, 0.68, 0.10), 2.4, 0.12
	)

	_mat_holo_portal = ShaderMaterial.new()
	_mat_holo_portal.shader = SHADER_HOLO
	_mat_holo_portal.set_shader_parameter("holo_color", Color(0.18, 0.92, 1.0, 1.0))
	_mat_holo_portal.set_shader_parameter("alpha_base", 0.28)

	_mat_holo_laser = ShaderMaterial.new()
	_mat_holo_laser.shader = SHADER_HOLO
	_mat_holo_laser.set_shader_parameter("holo_color", Color(1.0, 0.18, 0.48, 1.0))
	_mat_holo_laser.set_shader_parameter("alpha_base", 0.76)

	_mat_tower_violet = _make_tower_mat(Color(0.06, 0.06, 0.16), Color(0.16, 0.10, 0.30), Color(0.18, 0.95, 1.0), Color(1.0, 0.36, 0.76))
	_mat_tower_indigo = _make_tower_mat(Color(0.05, 0.08, 0.18), Color(0.14, 0.13, 0.32), Color(1.0, 0.74, 0.24), Color(0.18, 0.95, 1.0))

	_mat_billboard_logo = _make_billboard_mat("res://assets/textures/billboards/cyber_rift_neon.jpg", Color(1.0, 0.24, 0.74))
	_mat_billboard_holo = _make_billboard_mat("res://assets/textures/billboards/holo_cyborg_ad.jpg", Color(0.15, 0.94, 1.0))


func _make_tower_mat(base: Color, top: Color, win_a: Color, win_b: Color) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = SHADER_ARCH
	m.set_shader_parameter("base_color", base)
	m.set_shader_parameter("top_color", top)
	m.set_shader_parameter("window_color_a", win_a)
	m.set_shader_parameter("window_color_b", win_b)
	return m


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
		road_body.add_child(rail_mi)

		var rail_col := CollisionShape3D.new()
		rail_col.shape = rail_mesh.create_trimesh_shape()
		road_body.add_child(rail_col)

		# Glowing inner neon light strip running along the guardrail
		var strip_mesh := ProceduralMeshLib.create_ribbon_guardrail(_spline, s_f * (rail_x - s_f * 0.22), 0.14, 0.34, 200)
		var strip_mi := MeshInstance3D.new()
		strip_mi.mesh = strip_mesh
		strip_mi.material_override = _mat_neon_orange if s_f < 0.0 else _mat_neon_pink
		strip_mi.position.y = 0.35
		road_body.add_child(strip_mi)


func _build_circular_portals_and_billboards() -> void:
	var portal_mesh := ProceduralMeshLib.create_circular_mech_portal(road_width * 0.56, 1.25, 28)
	var inner_ring_mesh := ProceduralMeshLib.create_circular_mech_portal(road_width * 0.49, 0.32, 28)

	# 7 Circular Mech Ring Portals spaced around the circuit (with Portal #1 framed ~44m down the Start Straight!)
	var portal_fracs: Array = [0.082, 0.22, 0.38, 0.54, 0.70, 0.86, 0.985]
	for idx in range(portal_fracs.size()):
		var dist: float = float(portal_fracs[idx]) * _spline.loop_length
		var f: Dictionary = _spline.sample_track(dist)
		var holder := Node3D.new()
		holder.position = f["pos"]
		holder.basis = Basis.looking_at(f["forward"], Vector3.UP)
		add_child(holder)

		var outer_mi := MeshInstance3D.new()
		outer_mi.mesh = portal_mesh
		outer_mi.material_override = _mat_portal_mech
		holder.add_child(outer_mi)

		var inner_mi := MeshInstance3D.new()
		inner_mi.mesh = inner_ring_mesh
		inner_mi.material_override = _mat_neon_gold if idx == 0 else (_mat_neon_cyan if idx % 2 == 1 else _mat_neon_orange)
		holder.add_child(inner_mi)

	# Animated Highway Billboards & Wall-Run Neon Walls (canted toward oncoming racers for dramatic skyline framing!)
	var billboard_spots: Array = [
		{"frac": 0.048, "side": 1.0, "is_logo": true, "wallrun": false, "cant": 0.55},
		{"frac": 0.062, "side": -1.0, "is_logo": false, "wallrun": false, "cant": -0.48},
		{"frac": 0.14, "side": 1.0, "is_logo": true, "wallrun": true, "cant": 0.0},
		{"frac": 0.26, "side": -1.0, "is_logo": true, "wallrun": true, "cant": 0.0},
		{"frac": 0.44, "side": 1.0, "is_logo": false, "wallrun": true, "cant": 0.0},
		{"frac": 0.62, "side": -1.0, "is_logo": true, "wallrun": false, "cant": -0.45},
		{"frac": 0.78, "side": 1.0, "is_logo": false, "wallrun": true, "cant": 0.0},
	]
	for b_info: Dictionary in billboard_spots:
		var dist: float = float(b_info["frac"]) * _spline.loop_length
		var side: float = float(b_info["side"])
		var is_logo: bool = bool(b_info["is_logo"])
		var can_wallrun: bool = bool(b_info["wallrun"])
		var cant: float = float(b_info.get("cant", 0.0))
		_spawn_animated_billboard(dist, side, is_logo, can_wallrun, cant)


func _spawn_animated_billboard(dist: float, side: float, is_logo: bool, wallrun_enabled: bool, cant_rad: float = 0.0) -> void:
	var f: Dictionary = _spline.sample_track(dist)
	var lateral: float = (road_width * 0.5 + (0.35 if wallrun_enabled else 5.2)) * side
	var y_off: float = 2.8 if wallrun_enabled else 5.6

	var root := StaticBody3D.new()
	if wallrun_enabled:
		root.add_to_group("wallrun_surface")
	root.position = f["pos"] + f["right"] * lateral + Vector3(0.0, y_off, 0.0)
	root.basis = Basis.looking_at(f["forward"], Vector3.UP)
	add_child(root)

	var quad := QuadMesh.new()
	quad.size = Vector2(15.5, 5.2) if is_logo else Vector2(11.5, 7.6)

	var face := MeshInstance3D.new()
	face.mesh = quad
	face.material_override = _mat_billboard_logo if is_logo else _mat_billboard_holo
	face.rotation.y = (-PI * 0.5 if side > 0.0 else PI * 0.5) + cant_rad
	root.add_child(face)

	var back := MeshInstance3D.new()
	back.mesh = ProceduralMeshLib.create_chamfered_deck(0.45, quad.size.y + 0.4, quad.size.x + 0.4, 0.15)
	back.material_override = _mat_rail_metal
	back.rotation.y = cant_rad
	root.add_child(back)

	if wallrun_enabled:
		var col := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(0.65, quad.size.y, quad.size.x)
		col.shape = box
		root.add_child(col)


func _build_crates_coins_and_hazards() -> void:
	var crate_mesh := ProceduralMeshLib.create_mystery_crate_mesh(1.45)
	var coin_mesh := ProceduralMeshLib.create_lightning_coin_mesh(0.46, 0.14)

	# Mystery '?' Crates placed at tactical spots (including exact left-lane & mid-lane crates on the Start Straight like Reference Image 2!)
	var crate_placements: Array = [
		{"frac": 0.022, "lat": -5.2},
		{"frac": 0.056, "lat": -2.0},
		{"frac": 0.28, "lat": -3.8},
		{"frac": 0.28, "lat": 3.8},
		{"frac": 0.48, "lat": 0.0},
		{"frac": 0.66, "lat": -4.2},
		{"frac": 0.66, "lat": 4.2},
		{"frac": 0.84, "lat": 0.0},
	]
	for cp: Dictionary in crate_placements:
		_spawn_mystery_crate(float(cp["frac"]) * _spline.loop_length, float(cp["lat"]), crate_mesh)

	# Curving Golden Lightning Coin arcs leading through portals
	var arc_starts: Array = [0.032, 0.20, 0.38, 0.56, 0.74, 0.90]
	for a_idx in range(arc_starts.size()):
		var base_frac: float = float(arc_starts[a_idx])
		for c in range(7):
			var frac: float = base_frac + float(c) * 0.011
			var curve_lat: float = sin(float(c) * 0.55 + float(a_idx)) * 3.4
			_spawn_rift_coin(frac * _spline.loop_length, curve_lat, coin_mesh)

	# Speed Boost Pads around the circuit
	for p_frac in [0.03, 0.22, 0.41, 0.60, 0.80, 0.94]:
		var f: Dictionary = _spline.sample_track(float(p_frac) * _spline.loop_length)
		var pad := SpeedBoostPad.new()
		pad.position = f["pos"] + Vector3(0.0, 0.06, 0.0)
		pad.basis = Basis.looking_at(f["forward"], Vector3.UP)
		add_child(pad)

		var p_mi := MeshInstance3D.new()
		p_mi.mesh = ProceduralMeshLib.create_chamfered_deck(3.8, 0.14, 5.2, 0.12)
		p_mi.material_override = _mat_neon_cyan
		pad.add_child(p_mi)

		var p_col := CollisionShape3D.new()
		var p_box := BoxShape3D.new()
		p_box.size = Vector3(3.8, 0.6, 5.2)
		p_col.shape = p_box
		p_col.position.y = 0.25
		pad.add_child(p_col)

	# Obstacles & Traps: Moving Chevron Hover-Barriers & Overhead Slide Laser Grids
	for m_frac in [0.19, 0.37, 0.58, 0.77]:
		_spawn_moving_hover_barrier(float(m_frac) * _spline.loop_length)

	for s_frac in [0.25, 0.64]:
		_spawn_slide_laser_grid(float(s_frac) * _spline.loop_length)


func _spawn_mystery_crate(dist: float, lateral: float, mesh: ArrayMesh) -> void:
	var f: Dictionary = _spline.sample_track(dist)
	var crate := MysteryCrate.new()
	crate.position = f["pos"] + f["right"] * lateral + Vector3(0.0, 0.25, 0.0)
	crate.basis = Basis.looking_at(f["forward"], Vector3.UP)
	add_child(crate)

	var vis := Node3D.new()
	crate.add_child(vis)
	crate.visual_root = vis

	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = _mat_crate_gold
	vis.add_child(mi)

	# Metallic corner armor bands
	for y_band in [0.12, 1.32]:
		var band := MeshInstance3D.new()
		band.mesh = ProceduralMeshLib.create_chamfered_deck(1.56, 0.16, 1.56, 0.12)
		band.material_override = _mat_rail_metal
		band.position.y = float(y_band)
		vis.add_child(band)

	var col := CollisionShape3D.new()
	var sph := SphereShape3D.new()
	sph.radius = 1.25
	col.shape = sph
	col.position.y = 0.75
	crate.add_child(col)


func _spawn_rift_coin(dist: float, lateral: float, mesh: ArrayMesh) -> void:
	var f: Dictionary = _spline.sample_track(dist)
	var coin := RiftCoin.new()
	coin.position = f["pos"] + f["right"] * lateral + Vector3(0.0, 0.95, 0.0)
	coin.basis = Basis.looking_at(f["forward"], Vector3.UP)
	add_child(coin)

	var vis := Node3D.new()
	coin.add_child(vis)
	coin.visual_root = vis

	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = _mat_neon_gold
	vis.add_child(mi)

	var col := CollisionShape3D.new()
	var sph := SphereShape3D.new()
	sph.radius = 0.95
	col.shape = sph
	coin.add_child(col)


func _spawn_moving_hover_barrier(dist: float) -> void:
	var f: Dictionary = _spline.sample_track(dist)
	var mover := MovingObstacle.new()
	mover.position = f["pos"] + Vector3(0.0, 0.25, 0.0)
	mover.basis = Basis.looking_at(f["forward"], Vector3.UP)
	mover.move_offset = f["right"] * 4.4
	mover.cycle_speed = 1.75
	add_child(mover)

	var mi := MeshInstance3D.new()
	mi.mesh = ProceduralMeshLib.create_beveled_barrier(5.2, 1.25, 0.85)
	mi.material_override = _mat_neon_pink
	mover.add_child(mi)

	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(5.2, 1.25, 0.8)
	col.shape = box
	col.position.y = 0.625
	mover.add_child(col)


func _spawn_slide_laser_grid(dist: float) -> void:
	var f: Dictionary = _spline.sample_track(dist)
	var gate := StaticBody3D.new()
	gate.position = f["pos"]
	gate.basis = Basis.looking_at(f["forward"], Vector3.UP)
	add_child(gate)

	var beam_w: float = road_width - 1.4
	var beam := MeshInstance3D.new()
	beam.mesh = ProceduralMeshLib.create_beveled_barrier(beam_w, 1.7, 0.55)
	beam.material_override = _mat_holo_laser
	beam.position.y = 1.18
	gate.add_child(beam)

	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(beam_w, 1.7, 0.5)
	col.shape = box
	col.position.y = 2.02
	gate.add_child(col)


func _build_elevated_shortcut() -> void:
	# Elevated gold rooftop shortcut cutting across the East S-bend + Rotating Platform hub!
	var f_entry: Dictionary = _spline.sample_track(0.30 * _spline.loop_length)
	var f_mid: Dictionary = _spline.sample_track(0.36 * _spline.loop_length)

	var ramp := StaticBody3D.new()
	ramp.position = f_entry["pos"] - f_entry["right"] * 3.8
	ramp.basis = Basis.looking_at(f_entry["forward"], Vector3.UP)
	add_child(ramp)

	var r_mesh := ProceduralMeshLib.create_curved_ramp(4.8, 15.0, 3.8, 12)
	var r_mi := MeshInstance3D.new()
	r_mi.mesh = r_mesh
	r_mi.material_override = _mat_wet_road
	ramp.add_child(r_mi)
	var r_col := CollisionShape3D.new()
	r_col.shape = r_mesh.create_trimesh_shape()
	ramp.add_child(r_col)

	# Rotating Cyber Platform in the elevated shortcut!
	var rot_plat := RotatingPlatform.new()
	rot_plat.position = f_mid["pos"] - f_mid["right"] * 4.2 + Vector3(0.0, 3.8, 0.0)
	add_child(rot_plat)

	var hex_mi := MeshInstance3D.new()
	hex_mi.mesh = ProceduralMeshLib.create_floating_hex_platform(6.2, 0.65)
	hex_mi.material_override = _mat_portal_mech
	rot_plat.add_child(hex_mi)

	var ring_mi := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 5.6
	torus.outer_radius = 6.2
	ring_mi.mesh = torus
	ring_mi.material_override = _mat_neon_orange
	rot_plat.add_child(ring_mi)

	var h_col := CollisionShape3D.new()
	var cyl := CylinderShape3D.new()
	cyl.radius = 5.9
	cyl.height = 0.75
	h_col.shape = cyl
	h_col.position.y = -0.35
	rot_plat.add_child(h_col)


func _build_sunset_skyline() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 2089

	# Outer & inner courtyard skyscrapers framing the entire 3-lap circuit against the sunset sky
	for i in range(44):
		var frac: float = float(i) / 44.0
		var f: Dictionary = _spline.sample_track(frac * _spline.loop_length)
		for side in [-1.0, 1.0]:
			# Keep inner courtyard spacious so towers never clip the curved road
			var dist_out: float = rng.randf_range(26.0, 52.0) if float(side) < 0.0 else rng.randf_range(26.0, 44.0)
			if float(side) > 0.0 and i % 2 == 1:
				continue
			var pos: Vector3 = f["pos"] + f["right"] * (float(side) * dist_out)
			# Ensure tower doesn't accidentally sit too close to any part of the spline
			var nearest_d: float = _spline.get_closest_offset(pos)
			var nearest_pt: Vector3 = _spline.curve.sample_baked(nearest_d, true)
			if Vector2(pos.x - nearest_pt.x, pos.z - nearest_pt.z).length() < 21.0:
				continue

			var h: float = rng.randf_range(34.0, 88.0)
			var rx: float = rng.randf_range(5.5, 11.0)
			var rz: float = rng.randf_range(5.5, 11.0)

			var tower := MeshInstance3D.new()
			tower.mesh = ProceduralMeshLib.create_tapered_tower(rx, rz, h)
			tower.material_override = _mat_tower_violet if (i % 2 == 0) else _mat_tower_indigo
			tower.position = Vector3(pos.x, -22.0, pos.z)
			tower.rotation.y = rng.randf_range(0.0, PI)
			add_child(tower)
