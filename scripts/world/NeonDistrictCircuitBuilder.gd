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
const SHADER_ARCH: Shader = preload("res://shaders/npr/npr_architecture.gdshader")
const SHADER_HOLO: Shader = preload("res://shaders/npr/npr_hologram.gdshader")
const SHADER_BILLBOARD: Shader = preload("res://shaders/npr/npr_animated_billboard.gdshader")

@export var spline_path: NodePath = NodePath("../TrackSpline")
@export var road_width: float = 16.5

var _spline: TrackSpline = null
var _crate_mesh: ArrayMesh = null
var _coin_mesh: ArrayMesh = null

var _mat_wet_road: ShaderMaterial
var _mat_rail_metal: ShaderMaterial
var _mat_neon_orange: ShaderMaterial
var _mat_neon_pink: ShaderMaterial
var _mat_neon_cyan: ShaderMaterial
var _mat_neon_gold: ShaderMaterial
var _mat_portal_mech: ShaderMaterial
var _mat_holo_portal: ShaderMaterial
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
	_crate_mesh = ProceduralMeshLib.create_mystery_crate_mesh(1.45)
	_coin_mesh = ProceduralMeshLib.create_lightning_coin_mesh(0.46, 0.14)

	_build_main_loop_highway()
	_build_circular_portals_and_billboards()
	_build_all_seven_track_sections()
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

		var strip_mesh := ProceduralMeshLib.create_ribbon_guardrail(_spline, s_f * (rail_x - s_f * 0.22), 0.14, 0.34, 200)
		var strip_mi := MeshInstance3D.new()
		strip_mi.mesh = strip_mesh
		strip_mi.material_override = _mat_neon_orange if s_f < 0.0 else _mat_neon_pink
		strip_mi.position.y = 0.35
		road_body.add_child(strip_mi)


func _build_circular_portals_and_billboards() -> void:
	var portal_mesh := ProceduralMeshLib.create_circular_mech_portal(road_width * 0.56, 1.25, 28)
	var inner_ring_mesh := ProceduralMeshLib.create_circular_mech_portal(road_width * 0.49, 0.32, 28)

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
		holder.add_child(outer_mi)

		var inner_mi := MeshInstance3D.new()
		inner_mi.mesh = inner_ring_mesh
		inner_mi.material_override = _mat_neon_gold if (idx == 0 or idx == portal_fracs.size() - 1) else (_mat_neon_cyan if idx % 2 == 1 else _mat_neon_orange)
		holder.add_child(inner_mi)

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
	p_mi.mesh = ProceduralMeshLib.create_chamfered_deck(3.8, 0.14, 5.2, 0.12)
	p_mi.material_override = _mat_neon_cyan
	pad.add_child(p_mi)

	var p_col := CollisionShape3D.new()
	var p_box := BoxShape3D.new()
	p_box.size = Vector3(3.8, 0.6, 5.2)
	p_col.shape = p_box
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
	vis.add_child(mi)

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
	vis.add_child(mi)

	var col := CollisionShape3D.new()
	var sph := SphereShape3D.new()
	sph.radius = 0.95
	col.shape = sph
	coin.add_child(col)


func _build_sunset_skyline() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 2089

	for i in range(44):
		var frac: float = float(i) / 44.0
		var f: Dictionary = _spline.sample_track(frac * _spline.loop_length)
		for side in [-1.0, 1.0]:
			var dist_out: float = rng.randf_range(26.0, 52.0) if float(side) < 0.0 else rng.randf_range(26.0, 44.0)
			if float(side) > 0.0 and i % 2 == 1:
				continue
			var pos: Vector3 = f["pos"] + f["right"] * (float(side) * dist_out)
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
