class_name NeonDistrictArenaBuilder
extends Node3D
## Constructs the stylized NPR Neon District Multi-Route Arena & Maze.
## Zero plain boxes: uses chamfered decks, curved ramps, parabolic arches, beveled barriers,
## tapered multi-tier cyberpunk towers, hexagonal floating islands, and custom NPR shaders.

const SHADER_ARCH: Shader = preload("res://shaders/npr/npr_architecture.gdshader")
const SHADER_TRACK: Shader = preload("res://shaders/npr/npr_track_surface.gdshader")
const SHADER_HOLO: Shader = preload("res://shaders/npr/npr_hologram.gdshader")

var _mat_track_main: ShaderMaterial
var _mat_track_gold: ShaderMaterial
var _mat_track_maze: ShaderMaterial
var _mat_tower_indigo: ShaderMaterial
var _mat_tower_teal: ShaderMaterial
var _mat_maze_wall: ShaderMaterial
var _mat_barrier_coral: ShaderMaterial
var _mat_arch_cyan: ShaderMaterial
var _mat_arch_magenta: ShaderMaterial
var _mat_arch_gold: ShaderMaterial
var _mat_pylon_dark: ShaderMaterial
var _mat_core_gold: ShaderMaterial
var _mat_holo_cyan: ShaderMaterial
var _mat_holo_magenta: ShaderMaterial
var _mat_holo_gold: ShaderMaterial
var _mat_holo_laser: ShaderMaterial


func _ready() -> void:
	_init_materials()
	_build_zone1_start_boulevard()
	_build_zone2_cyber_maze_plaza()
	_build_zone3_skyline_islands()
	_build_zone4_finish_stadium()
	_build_city_skyline()


func _init_materials() -> void:
	_mat_track_main = _make_track_mat(Color(0.15, 0.19, 0.34), Color(0.18, 0.94, 1.0), Color(1.0, 0.28, 0.72), 4.2)
	_mat_track_gold = _make_track_mat(Color(0.22, 0.19, 0.38), Color(1.0, 0.85, 0.22), Color(1.0, 0.52, 0.18), 3.0)
	_mat_track_maze = _make_track_mat(Color(0.18, 0.14, 0.32), Color(1.0, 0.28, 0.72), Color(0.18, 0.94, 1.0), 3.6)

	_mat_tower_indigo = _make_arch_mat(Color(0.15, 0.18, 0.36), Color(0.34, 0.24, 0.58), Color(0.18, 0.95, 1.0), Color(1.0, 0.36, 0.76), 1.0)
	_mat_tower_teal = _make_arch_mat(Color(0.12, 0.25, 0.40), Color(0.24, 0.46, 0.66), Color(1.0, 0.86, 0.25), Color(0.18, 0.96, 1.0), 1.0)
	_mat_maze_wall = _make_arch_mat(Color(0.18, 0.16, 0.38), Color(0.38, 0.24, 0.64), Color(1.0, 0.28, 0.74), Color(0.18, 0.94, 1.0), 0.0)

	_mat_barrier_coral = HumanoidMeshBuilder.make_npr_material(Color(1.0, 0.36, 0.24), Color(1.0, 0.90, 0.32), 0.30, 0.32, Color(1.0, 0.30, 0.15), 0.35, 0.14)
	_mat_arch_cyan = HumanoidMeshBuilder.make_npr_material(Color(0.18, 0.92, 1.0), Color(0.7, 1.0, 1.0), 0.40, 0.22, Color(0.12, 0.92, 1.0), 1.6, 0.08)
	_mat_arch_magenta = HumanoidMeshBuilder.make_npr_material(Color(1.0, 0.26, 0.68), Color(1.0, 0.75, 0.92), 0.40, 0.22, Color(1.0, 0.22, 0.65), 1.6, 0.08)
	_mat_arch_gold = HumanoidMeshBuilder.make_npr_material(Color(1.0, 0.84, 0.22), Color(1.0, 0.96, 0.7), 0.45, 0.22, Color(1.0, 0.80, 0.18), 1.5, 0.08)
	_mat_pylon_dark = HumanoidMeshBuilder.make_npr_material(Color(0.16, 0.20, 0.36), Color(0.22, 0.94, 1.0), 0.55, 0.30, Color.BLACK, 0.0, 0.12)
	_mat_core_gold = HumanoidMeshBuilder.make_npr_material(Color(1.0, 0.86, 0.22), Color(1.0, 1.0, 0.75), 0.30, 0.15, Color(1.0, 0.82, 0.15), 2.8, 0.0)

	_mat_holo_cyan = _make_holo_mat(Color(0.12, 0.95, 1.0), 0.42)
	_mat_holo_magenta = _make_holo_mat(Color(1.0, 0.24, 0.70), 0.48)
	_mat_holo_gold = _make_holo_mat(Color(1.0, 0.86, 0.20), 0.46)
	_mat_holo_laser = _make_holo_mat(Color(1.0, 0.18, 0.36), 0.74)


func _make_track_mat(road: Color, stripe: Color, accent: Color, lane_w: float) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = SHADER_TRACK
	m.set_shader_parameter("road_color", road)
	m.set_shader_parameter("lane_stripe_color", stripe)
	m.set_shader_parameter("accent_color", accent)
	m.set_shader_parameter("lane_width", lane_w)
	return m


func _make_arch_mat(base: Color, top: Color, win_a: Color, win_b: Color, enable_win: float) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = SHADER_ARCH
	m.set_shader_parameter("base_color", base)
	m.set_shader_parameter("top_color", top)
	m.set_shader_parameter("window_color_a", win_a)
	m.set_shader_parameter("window_color_b", win_b)
	m.set_shader_parameter("enable_windows", enable_win)
	return m


func _make_holo_mat(col: Color, alpha: float) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = SHADER_HOLO
	m.set_shader_parameter("holo_color", col)
	m.set_shader_parameter("alpha_base", alpha)
	return m


# ---------------------------------------------------------------------------
# ZONE 1: Grand Start Boulevard (z = +12 to -85)
# ---------------------------------------------------------------------------
func _build_zone1_start_boulevard() -> void:
	_add_chamfered_deck(Vector3(0.0, -0.75, -37.0), 15.0, 1.5, 98.0, _mat_track_main)
	_add_parabolic_arch(Vector3(0.0, 0.0, -4.0), 17.0, 9.5, _mat_arch_cyan)
	_add_parabolic_arch(Vector3(0.0, 0.0, -46.0), 17.0, 9.0, _mat_arch_magenta)

	# Speed pad launch out of the start gate
	_add_speed_pad(Vector3(0.0, 0.05, -16.0))

	# Parkour rhythm: vault barrier -> slide laser gate -> staggered barriers
	_add_vault_barrier(Vector3(0.0, 0.0, -32.0), 11.5, 1.05, 1.0)
	_add_slide_laser_gate(Vector3(0.0, 0.0, -52.0), 13.0)
	_add_vault_barrier(Vector3(-4.0, 0.0, -68.0), 5.5, 1.05, 1.0)
	_add_vault_barrier(Vector3(4.0, 0.0, -75.0), 5.5, 1.05, 1.0)

	# Guiding Energy Cores
	for z in [-12, -22, -40, -60]:
		_add_energy_core(Vector3(0.0, 1.15, float(z)))

	# Checkpoint 1 at entrance to the 3-way Cyber Maze Plaza
	_add_checkpoint(Vector3(0.0, 0.0, -84.0), 15.0, 1)


# ---------------------------------------------------------------------------
# ZONE 2: The Cyber Maze Plaza — 3 Interconnected Routes (z = -85 to -195)
# ---------------------------------------------------------------------------
func _build_zone2_cyber_maze_plaza() -> void:
	# Wide plaza deck covering Center + Left + Right Maze Wings (x = -14 to +22, z = -85 to -195)
	_add_chamfered_deck(Vector3(4.0, -0.75, -140.0), 38.0, 1.5, 112.0, _mat_track_maze)

	# --- ROUTE A: CENTER FAST-LINE (x = -4 to +4) ---
	_add_speed_pad(Vector3(0.0, 0.05, -104.0))
	_add_moving_laser_door(Vector3(0.0, 0.0, -124.0), 5.2, 3.2, Vector3(4.2, 0.0, 0.0), 1.7, 0.0)
	_add_moving_laser_door(Vector3(0.0, 0.0, -148.0), 5.2, 3.2, Vector3(-4.2, 0.0, 0.0), 1.9, 1.5)
	_add_slide_laser_gate(Vector3(0.0, 0.0, -172.0), 10.5)
	_add_energy_core(Vector3(0.0, 1.15, -136.0))
	_add_energy_core(Vector3(0.0, 1.15, -160.0))

	# Sculpted maze divider walls separating center from right alley maze
	_add_maze_wall(Vector3(6.5, 0.0, -110.0), 1.4, 3.8, 28.0)
	_add_maze_wall(Vector3(6.5, 0.0, -158.0), 1.4, 3.8, 34.0)

	# --- ROUTE B: LEFT ELEVATED ROOFTOP SKYBRIDGE SHORTCUT (Gold, x = -9.0) ---
	_add_curved_ramp(Vector3(-9.0, 0.0, -98.0), 5.0, 16.0, 3.8, _mat_track_gold)
	_add_chamfered_deck(Vector3(-9.0, 3.4, -140.0), 5.2, 0.8, 68.0, _mat_track_gold)
	_add_curved_ramp_down(Vector3(-9.0, 0.0, -182.0), 5.0, 16.0, 3.8, _mat_track_gold)
	_add_parabolic_arch(Vector3(-9.0, 3.8, -128.0), 6.2, 4.8, _mat_arch_gold)
	_add_parabolic_arch(Vector3(-9.0, 3.8, -156.0), 6.2, 4.8, _mat_arch_gold)
	_add_shortcut_trigger(Vector3(-9.0, 3.8, -128.0), 5.2, "neon_skybridge", 45)
	for z in [-118, -132, -146, -160]:
		_add_energy_core(Vector3(-9.0, 4.9, float(z)))

	# --- ROUTE C: RIGHT NEON ALLEY MAZE (Magenta, x = +7.5 to +20.0) ---
	# Outer right perimeter wall
	_add_maze_wall(Vector3(21.5, 0.0, -140.0), 1.6, 4.4, 102.0)
	# Internal staggered maze baffle walls creating fun slalom turns + secret core alcove
	_add_maze_wall(Vector3(12.0, 0.0, -112.0), 9.5, 3.8, 1.4)
	_add_maze_wall(Vector3(16.0, 0.0, -130.0), 9.5, 3.8, 1.4)
	_add_maze_wall(Vector3(11.5, 0.0, -150.0), 8.5, 3.8, 1.4)
	_add_moving_laser_door(Vector3(14.0, 0.0, -168.0), 5.5, 3.4, Vector3(3.2, 0.0, 0.0), 1.5, 0.8)
	_add_speed_pad(Vector3(14.5, 0.05, -180.0))
	_add_shortcut_trigger(Vector3(14.5, 0.0, -140.0), 6.5, "neon_alley_vault", 40)
	# Hidden bonus Energy Core cluster inside the maze alley
	_add_energy_core(Vector3(17.5, 1.15, -120.0))
	_add_energy_core(Vector3(10.5, 1.15, -140.0))
	_add_energy_core(Vector3(17.5, 1.15, -158.0))

	# Checkpoint 2 at the Maze Plaza exit
	_add_checkpoint(Vector3(0.0, 0.0, -193.0), 22.0, 2)


# ---------------------------------------------------------------------------
# ZONE 3: Skyline Vertical Hex-Island Arena (z = -196 to -268)
# ---------------------------------------------------------------------------
func _build_zone3_skyline_islands() -> void:
	# Launch boost pad at edge of Plaza
	_add_speed_pad(Vector3(0.0, 0.05, -190.0))

	# Sculpted floating hexagonal sky-islands with dual-path choices (all gaps <= 7.2m)
	_add_hex_island(Vector3(0.0, 0.5, -206.0), 5.4)
	_add_hex_island(Vector3(-5.8, 1.3, -220.0), 4.8)
	_add_hex_island(Vector3(5.8, 1.3, -220.0), 4.8)
	_add_hex_island(Vector3(0.0, 2.0, -234.0), 5.6)
	_add_hex_island(Vector3(-4.5, 1.6, -248.0), 4.8)
	_add_hex_island(Vector3(4.5, 1.6, -248.0), 4.8)
	_add_hex_island(Vector3(0.0, 1.0, -261.0), 5.5)

	_add_energy_core(Vector3(0.0, 1.7, -206.0))
	_add_energy_core(Vector3(-5.8, 2.5, -220.0))
	_add_energy_core(Vector3(5.8, 2.5, -220.0))
	_add_energy_core(Vector3(0.0, 3.2, -234.0))

	# Checkpoint 3 on landing bridge before Final Sprint
	_add_chamfered_deck(Vector3(0.0, -0.75, -280.0), 16.0, 1.5, 26.0, _mat_track_main)
	_add_checkpoint(Vector3(0.0, 0.0, -272.0), 16.0, 3)


# ---------------------------------------------------------------------------
# ZONE 4: Rift Core Finish Stadium (z = -293 to -348)
# ---------------------------------------------------------------------------
func _build_zone4_finish_stadium() -> void:
	_add_chamfered_deck(Vector3(0.0, -0.75, -320.0), 18.0, 1.5, 58.0, _mat_track_main)
	_add_speed_pad(Vector3(-3.5, 0.05, -292.0))
	_add_speed_pad(Vector3(3.5, 0.05, -292.0))
	_add_vault_barrier(Vector3(0.0, 0.0, -306.0), 9.0, 1.05, 1.0)
	_add_checkpoint(Vector3(0.0, 0.0, -315.0), 17.0, 4)

	# Grand Finish Stadium Arches + Holographic Finish Portal
	_add_parabolic_arch(Vector3(0.0, 0.0, -326.0), 20.0, 11.5, _mat_arch_cyan)
	_add_parabolic_arch(Vector3(0.0, 0.0, -334.0), 22.0, 13.0, _mat_arch_gold)
	_add_finish_portal(Vector3(0.0, 0.0, -334.0), 18.0)


# ---------------------------------------------------------------------------
# PANORAMIC NPR CYBERPUNK SKYLINE
# ---------------------------------------------------------------------------
func _build_city_skyline() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 2077
	for i in range(26):
		var z: float = 16.0 - float(i) * 14.5
		for side in [-1.0, 1.0]:
			var s_f: float = float(side)
			var base_x: float = 28.0 if s_f < 0.0 else 33.0
			var x: float = s_f * (base_x + rng.randf_range(0.0, 18.0))
			var h: float = rng.randf_range(26.0, 72.0)
			var rx: float = rng.randf_range(4.8, 9.5)
			var rz: float = rng.randf_range(4.8, 9.5)

			var tower := MeshInstance3D.new()
			tower.mesh = ProceduralMeshLib.create_tapered_tower(rx, rz, h)
			tower.material_override = _mat_tower_indigo if (i % 2 == 0) else _mat_tower_teal
			tower.position = Vector3(x, -16.0, z)
			tower.rotation.y = deg_to_rad(22.5)
			add_child(tower)

			# Glowing vertical neon spire beacon on every other skyscraper
			if i % 2 == 0:
				var spire := MeshInstance3D.new()
				spire.mesh = ProceduralMeshLib.create_hex_pylon(0.45, 9.0)
				spire.material_override = _mat_arch_cyan if (i % 4 == 0) else _mat_arch_magenta
				spire.position = Vector3(x, h - 17.5, z)
				add_child(spire)


# ---------------------------------------------------------------------------
# SCULPTED ARCHITECTURAL BUILDER HELPERS
# ---------------------------------------------------------------------------
func _add_chamfered_deck(center: Vector3, width: float, height: float, length: float, mat: Material) -> void:
	var body := StaticBody3D.new()
	body.position = center
	add_child(body)

	var mi := MeshInstance3D.new()
	mi.mesh = ProceduralMeshLib.create_chamfered_deck(width, height, length, 0.75)
	mi.material_override = mat
	body.add_child(mi)

	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(width, height, length)
	col.shape = box
	body.add_child(col)

	# Glowing beveled cyber edge curbs on left & right sides
	for side in [-1.0, 1.0]:
		var s_f: float = float(side)
		var curb := MeshInstance3D.new()
		curb.mesh = ProceduralMeshLib.create_chamfered_deck(0.42, 0.34, length, 0.14)
		curb.material_override = _mat_arch_cyan if s_f < 0.0 else _mat_arch_magenta
		curb.position = Vector3(s_f * (width * 0.5 - 0.18), height * 0.5 + 0.14, 0.0)
		body.add_child(curb)


func _add_curved_ramp(pos: Vector3, width: float, length: float, rise: float, mat: Material) -> void:
	var body := StaticBody3D.new()
	body.position = pos
	add_child(body)

	var mesh := ProceduralMeshLib.create_curved_ramp(width, length, rise, 12)
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	body.add_child(mi)

	var col := CollisionShape3D.new()
	col.shape = mesh.create_trimesh_shape()
	body.add_child(col)


func _add_curved_ramp_down(pos: Vector3, width: float, length: float, rise: float, mat: Material) -> void:
	var body := StaticBody3D.new()
	body.position = pos
	body.rotation.y = PI
	add_child(body)

	var mesh := ProceduralMeshLib.create_curved_ramp(width, length, rise, 12)
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	body.add_child(mi)

	var col := CollisionShape3D.new()
	col.shape = mesh.create_trimesh_shape()
	body.add_child(col)


func _add_vault_barrier(pos: Vector3, width: float, height: float, depth: float) -> void:
	var body := StaticBody3D.new()
	body.position = pos
	add_child(body)

	var mi := MeshInstance3D.new()
	mi.mesh = ProceduralMeshLib.create_beveled_barrier(width, height, depth)
	mi.material_override = _mat_barrier_coral
	body.add_child(mi)

	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(width, height, depth * 0.78)
	col.shape = box
	col.position = Vector3(0.0, height * 0.5, 0.0)
	body.add_child(col)


func _add_slide_laser_gate(pos: Vector3, width: float) -> void:
	var body := StaticBody3D.new()
	body.position = pos
	add_child(body)

	# Hexagonal glowing pylons on left & right
	for side in [-1.0, 1.0]:
		var pylon := MeshInstance3D.new()
		pylon.mesh = ProceduralMeshLib.create_hex_pylon(0.42, 3.2)
		pylon.material_override = _mat_pylon_dark
		pylon.position = Vector3(float(side) * (width * 0.5), 0.0, 0.0)
		body.add_child(pylon)

	# Holographic laser energy curtain suspended at y = 1.15m..2.85m (slide under at 0.9m!)
	var beam_h: float = 1.65
	var beam := MeshInstance3D.new()
	beam.mesh = ProceduralMeshLib.create_beveled_barrier(width - 0.5, beam_h, 0.55)
	beam.material_override = _mat_holo_laser
	beam.position = Vector3(0.0, 1.18, 0.0)
	body.add_child(beam)

	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(width - 0.4, beam_h, 0.5)
	col.shape = box
	col.position = Vector3(0.0, 1.18 + beam_h * 0.5, 0.0)
	body.add_child(col)


func _add_maze_wall(pos: Vector3, width: float, height: float, length: float) -> void:
	var body := StaticBody3D.new()
	body.position = pos
	add_child(body)

	var mi := MeshInstance3D.new()
	mi.mesh = ProceduralMeshLib.create_chamfered_deck(width, height, length, 0.28)
	mi.material_override = _mat_maze_wall
	mi.position = Vector3(0.0, height * 0.5, 0.0)
	body.add_child(mi)

	# Glowing magenta crown strip along top of maze wall
	var crown := MeshInstance3D.new()
	crown.mesh = ProceduralMeshLib.create_chamfered_deck(width * 0.65, 0.22, length, 0.08)
	crown.material_override = _mat_arch_magenta
	crown.position = Vector3(0.0, height + 0.1, 0.0)
	body.add_child(crown)

	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(width, height, length)
	col.shape = box
	col.position = Vector3(0.0, height * 0.5, 0.0)
	body.add_child(col)


func _add_moving_laser_door(pos: Vector3, width: float, height: float, offset: Vector3, speed: float, phase: float) -> void:
	var mover := MovingObstacle.new()
	mover.position = pos
	mover.move_offset = offset
	mover.cycle_speed = speed
	mover.phase_offset = phase
	add_child(mover)

	var mi := MeshInstance3D.new()
	mi.mesh = ProceduralMeshLib.create_beveled_barrier(width, height, 0.72)
	mi.material_override = _mat_holo_laser
	mover.add_child(mi)

	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(width, height, 0.65)
	col.shape = box
	col.position = Vector3(0.0, height * 0.5, 0.0)
	mover.add_child(col)


func _add_hex_island(pos: Vector3, radius: float) -> void:
	var body := StaticBody3D.new()
	body.position = pos
	add_child(body)

	var mesh := ProceduralMeshLib.create_floating_hex_platform(radius, 0.7)
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = _mat_track_main
	body.add_child(mi)

	# Glowing outer hex halo ring
	var ring := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = radius * 0.90
	torus.outer_radius = radius * 1.02
	torus.rings = 6
	torus.ring_segments = 8
	ring.mesh = torus
	ring.material_override = _mat_arch_cyan
	ring.position = Vector3(0.0, -0.1, 0.0)
	body.add_child(ring)

	var col := CollisionShape3D.new()
	var cyl := CylinderShape3D.new()
	cyl.radius = radius * 0.94
	cyl.height = 0.75
	col.shape = cyl
	col.position = Vector3(0.0, -0.375, 0.0)
	body.add_child(col)


func _add_parabolic_arch(pos: Vector3, span: float, peak_h: float, mat: Material) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = ProceduralMeshLib.create_parabolic_arch(span, peak_h, 0.52, 22, 8)
	mi.material_override = mat
	mi.position = pos
	add_child(mi)


func _add_speed_pad(pos: Vector3) -> void:
	var pad := SpeedBoostPad.new()
	pad.position = pos
	add_child(pad)

	var mi := MeshInstance3D.new()
	mi.mesh = ProceduralMeshLib.create_chamfered_deck(3.6, 0.14, 5.0, 0.12)
	mi.material_override = _mat_holo_cyan
	pad.add_child(mi)

	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(3.6, 0.55, 5.0)
	col.shape = box
	col.position = Vector3(0.0, 0.25, 0.0)
	pad.add_child(col)


func _add_energy_core(pos: Vector3) -> void:
	var core := EnergyCorePickup.new()
	core.position = pos
	add_child(core)

	var mi := MeshInstance3D.new()
	mi.mesh = ProceduralMeshLib.create_energy_core_mesh(0.46)
	mi.material_override = _mat_core_gold
	core.add_child(mi)

	var ring := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 0.56
	torus.outer_radius = 0.64
	ring.mesh = torus
	ring.material_override = _mat_arch_cyan
	ring.rotation = Vector3(deg_to_rad(65.0), 0.0, 0.0)
	core.add_child(ring)

	var col := CollisionShape3D.new()
	var sph := SphereShape3D.new()
	sph.radius = 0.85
	col.shape = sph
	core.add_child(col)


func _add_checkpoint(pos: Vector3, span: float, index: int) -> void:
	var gate := CheckpointGate.new()
	gate.position = pos
	gate.checkpoint_index = index
	add_child(gate)

	var arch_mi := MeshInstance3D.new()
	arch_mi.mesh = ProceduralMeshLib.create_parabolic_arch(span, 7.6, 0.44, 18, 8)
	var holo_mat := _mat_holo_cyan.duplicate() as ShaderMaterial
	arch_mi.material_override = holo_mat
	gate.add_child(arch_mi)
	gate.set_holo_mesh(arch_mi)

	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(span, 7.5, 2.2)
	col.shape = box
	col.position = Vector3(0.0, 3.75, 0.0)
	gate.add_child(col)


func _add_shortcut_trigger(pos: Vector3, width: float, sc_id: String, bonus: int) -> void:
	var gate := CheckpointGate.new()
	gate.position = pos
	gate.is_shortcut_trigger = true
	gate.shortcut_id = sc_id
	gate.shortcut_bonus = bonus
	add_child(gate)

	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(width, 4.5, 2.5)
	col.shape = box
	col.position = Vector3(0.0, 2.25, 0.0)
	gate.add_child(col)


func _add_finish_portal(pos: Vector3, span: float) -> void:
	var portal := FinishPortal.new()
	portal.position = pos
	add_child(portal)

	var curtain := MeshInstance3D.new()
	curtain.mesh = ProceduralMeshLib.create_parabolic_arch(span - 1.5, 10.5, 0.85, 20, 8)
	curtain.material_override = _mat_holo_gold
	portal.add_child(curtain)

	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(span, 9.5, 2.8)
	col.shape = box
	col.position = Vector3(0.0, 4.75, 0.0)
	portal.add_child(col)

