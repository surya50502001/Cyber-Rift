class_name ObstacleBase
extends Node3D
## Shared base class for all Cyber Rift dedicated gameplay obstacles.
## Provides:
## - Clear TelegraphState machine (SAFE, WARNING, DANGER, COOLDOWN)
## - Safe/Warning/Danger NPR material & status color helpers
## - Procedural AudioStreamWAV hit, warning, and mechanical thud SFX
## - CombatVFXManager feedback & clean apply_hazard_to_actor() routing
## - Sculpted procedural mesh helpers (beveled bars, chevron arrows, reticles)

enum TelegraphState {
	SAFE,
	WARNING,
	DANGER,
	COOLDOWN,
}

signal telegraph_state_changed(new_state: int)
signal actor_hit(actor: Node3D, damage: float)

const SHADER_HOLO: Shader = preload("res://shaders/npr/npr_hologram.gdshader")
const SHADER_BEAM: Shader = preload("res://shaders/npr/npr_plasma_beam.gdshader")

const COLOR_SAFE := Color(0.10, 0.96, 0.64, 1.0)
const COLOR_WARNING := Color(1.0, 0.68, 0.10, 1.0)
const COLOR_DANGER := Color(1.0, 0.14, 0.32, 1.0)
const COLOR_COOLDOWN := Color(0.24, 0.42, 0.68, 1.0)
const COLOR_ARMOR_DARK := Color(0.14, 0.16, 0.26, 1.0)
const COLOR_ARMOR_MID := Color(0.20, 0.24, 0.38, 1.0)

@export var obstacle_id: String = "obstacle"
@export var hazard_damage: float = 18.0
@export var hit_cooldown_sec: float = 0.65
@export var sfx_enabled: bool = true

var telegraph_state: TelegraphState = TelegraphState.SAFE

var _hit_timestamps_ms: Dictionary = {}
var _vfx_mgr: CombatVFXManager = null
var _sfx_player: AudioStreamPlayer3D = null
var _built: bool = false

static var _cached_hit_wav: AudioStreamWAV = null
static var _cached_warn_wav: AudioStreamWAV = null
static var _cached_mech_wav: AudioStreamWAV = null


func _ready() -> void:
	add_to_group("track_obstacle")
	_setup_audio_player()
	if not _built:
		_built = true
		_build_obstacle()


func _build_obstacle() -> void:
	pass


func _setup_audio_player() -> void:
	if _sfx_player != null:
		return
	_sfx_player = AudioStreamPlayer3D.new()
	_sfx_player.name = "ObstacleSFX"
	_sfx_player.max_distance = 36.0
	_sfx_player.unit_size = 6.0
	_sfx_player.volume_db = -8.0
	add_child(_sfx_player)


func set_telegraph_state(new_state: TelegraphState) -> void:
	if telegraph_state == new_state:
		return
	telegraph_state = new_state
	telegraph_state_changed.emit(int(new_state))
	if new_state == TelegraphState.WARNING:
		play_warning_sfx()


func get_telegraph_color(state: TelegraphState = telegraph_state) -> Color:
	match state:
		TelegraphState.SAFE:
			return COLOR_SAFE
		TelegraphState.WARNING:
			return COLOR_WARNING
		TelegraphState.DANGER:
			return COLOR_DANGER
		_:
			return COLOR_COOLDOWN


func apply_hazard_to_actor(
	body: Node,
	dmg: float = -1.0,
	kb: Vector3 = Vector3.ZERO,
	shake: float = 0.26,
	hit_pos: Vector3 = Vector3.INF
) -> bool:
	if body == null or not is_instance_valid(body):
		return false
	if not (body is CharacterBody3D) and not body.is_in_group("combat_racer"):
		return false

	var actor := body as Node3D
	var id: int = actor.get_instance_id()
	var now_ms: int = Time.get_ticks_msec()
	var prev_ms: int = int(_hit_timestamps_ms.get(id, -999999))
	if float(now_ms - prev_ms) * 0.001 < hit_cooldown_sec:
		return false
	_hit_timestamps_ms[id] = now_ms

	var final_dmg: float = hazard_damage if dmg < 0.0 else dmg
	var impact_pos: Vector3 = hit_pos if hit_pos.is_finite() else (actor.global_position + Vector3(0.0, 1.0, 0.0))

	var handled_vfx: bool = false
	if actor.has_method("on_obstacle_hazard_hit"):
		actor.call("on_obstacle_hazard_hit", final_dmg, kb, shake, impact_pos)
		handled_vfx = actor.get_node_or_null("CombatController") != null
	else:
		var cc := actor.get_node_or_null("CombatController") as CombatController
		if cc != null:
			cc.receive_hit(final_dmg, kb, impact_pos, final_dmg >= 18.0)
			handled_vfx = true
		elif actor.has_method("on_combat_damaged"):
			actor.call("on_combat_damaged", final_dmg, kb)

	if not handled_vfx:
		var vfx := _get_vfx_manager()
		if vfx != null:
			vfx.spawn_impact_explosion(impact_pos, final_dmg >= 18.0)

	play_hit_sfx()
	actor_hit.emit(actor, final_dmg)
	return true


func spawn_obstacle_vfx_burst(world_pos: Vector3, is_heavy: bool = true) -> void:
	var vfx := _get_vfx_manager()
	if vfx != null:
		vfx.spawn_impact_explosion(world_pos, is_heavy)


func _get_vfx_manager() -> CombatVFXManager:
	if _vfx_mgr == null or not is_instance_valid(_vfx_mgr):
		if is_inside_tree():
			_vfx_mgr = get_tree().get_first_node_in_group("combat_vfx_manager") as CombatVFXManager
	return _vfx_mgr


func play_hit_sfx() -> void:
	if not sfx_enabled or _sfx_player == null or not is_inside_tree():
		return
	_sfx_player.stream = _get_hit_wav()
	_sfx_player.pitch_scale = randf_range(0.92, 1.08)
	_sfx_player.play()


func play_warning_sfx() -> void:
	if not sfx_enabled or _sfx_player == null or not is_inside_tree():
		return
	_sfx_player.stream = _get_warn_wav()
	_sfx_player.pitch_scale = 1.0
	_sfx_player.play()


func play_mech_sfx() -> void:
	if not sfx_enabled or _sfx_player == null or not is_inside_tree():
		return
	_sfx_player.stream = _get_mech_wav()
	_sfx_player.pitch_scale = randf_range(0.94, 1.06)
	_sfx_player.play()


func make_armor_mat(
	albedo: Color = COLOR_ARMOR_DARK,
	rim: Color = Color(0.20, 0.90, 1.0, 1.0),
	metallic: float = 0.62,
	roughness: float = 0.28,
	emission: Color = Color.BLACK,
	emission_strength: float = 0.0,
	panel_strength: float = 0.16
) -> ShaderMaterial:
	return HumanoidMeshBuilder.make_npr_material(
		albedo, rim, metallic, roughness, emission, emission_strength, panel_strength
	)


func make_status_mat(col: Color, emission_strength: float = 2.4) -> ShaderMaterial:
	return HumanoidMeshBuilder.make_npr_material(
		col, Color(1.0, 1.0, 1.0, 1.0), 0.22, 0.22, col, emission_strength, 0.04
	)


func update_status_mat(mat: ShaderMaterial, col: Color, emission_strength: float = 2.4) -> void:
	if mat == null:
		return
	mat.set_shader_parameter("albedo_color", col)
	mat.set_shader_parameter("emission_color", col)
	mat.set_shader_parameter("emission_strength", emission_strength)


func make_holo_mat(
	col: Color,
	alpha_base: float = 0.56,
	scanline_density: float = 26.0,
	scroll_speed: float = 3.0,
	emission_boost: float = 2.4
) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = SHADER_HOLO
	m.set_shader_parameter("holo_color", col)
	m.set_shader_parameter("alpha_base", alpha_base)
	m.set_shader_parameter("scanline_density", scanline_density)
	m.set_shader_parameter("scroll_speed", scroll_speed)
	m.set_shader_parameter("emission_boost", emission_boost)
	return m


func make_energy_mat(
	core_col: Color = Color(1.0, 0.88, 0.92, 1.0),
	corona_col: Color = Color(1.0, 0.16, 0.42, 1.0),
	scroll_speed: float = 18.0,
	energy_mult: float = 2.8
) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = SHADER_BEAM
	m.set_shader_parameter("core_color", core_col)
	m.set_shader_parameter("corona_color", corona_col)
	m.set_shader_parameter("scroll_speed", scroll_speed)
	m.set_shader_parameter("energy_mult", energy_mult)
	return m


func create_hazard_area(area_name: String, shape: Shape3D, local_pos: Vector3 = Vector3.ZERO) -> Area3D:
	var area := Area3D.new()
	area.name = area_name
	area.collision_layer = 0
	area.collision_mask = 3 # Layers 1 & 2 (Player & AI rivals are on layer 2)
	area.monitoring = true
	area.monitorable = false
	area.position = local_pos

	var col := CollisionShape3D.new()
	col.name = "CollisionShape3D"
	col.shape = shape
	area.add_child(col)
	return area


static func create_chevron_mesh(width: float = 1.6, length: float = 1.2, thickness: float = 0.12) -> ArrayMesh:
	# Pointing toward -Z (forward along track)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var hw: float = width * 0.5
	var hl: float = length * 0.5
	var arm: float = width * 0.24
	var ht: float = thickness * 0.5

	var pts: Array[Vector2] = [
		Vector2(0.0, -hl),
		Vector2(hw, hl * 0.45),
		Vector2(hw - arm, hl),
		Vector2(0.0, -hl + arm * 1.15),
		Vector2(-hw + arm, hl),
		Vector2(-hw, hl * 0.45),
	]
	# Triangulate two wings of chevron cleanly (top + bottom + perimeter)
	var tris: Array = [
		[0, 1, 2], [0, 2, 3],
		[0, 3, 4], [0, 4, 5],
	]
	for tri in tris:
		var a: Vector2 = pts[tri[0]]
		var b: Vector2 = pts[tri[1]]
		var c: Vector2 = pts[tri[2]]
		# Top (+Y)
		st.add_vertex(Vector3(a.x, ht, a.y))
		st.add_vertex(Vector3(b.x, ht, b.y))
		st.add_vertex(Vector3(c.x, ht, c.y))
		# Bottom (-Y)
		st.add_vertex(Vector3(a.x, -ht, a.y))
		st.add_vertex(Vector3(c.x, -ht, c.y))
		st.add_vertex(Vector3(b.x, -ht, b.y))

	for i in range(pts.size()):
		var j: int = (i + 1) % pts.size()
		var p0 := Vector3(pts[i].x, ht, pts[i].y)
		var p1 := Vector3(pts[j].x, ht, pts[j].y)
		var p2 := Vector3(pts[j].x, -ht, pts[j].y)
		var p3 := Vector3(pts[i].x, -ht, pts[i].y)
		st.add_vertex(p0)
		st.add_vertex(p1)
		st.add_vertex(p2)
		st.add_vertex(p0)
		st.add_vertex(p2)
		st.add_vertex(p3)

	st.generate_normals()
	return st.commit()


static func create_danger_ring_mesh(inner_r: float, outer_r: float, segments: int = 24, height: float = 0.06) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(segments):
		var a0: float = TAU * float(i) / float(segments)
		var a1: float = TAU * float(i + 1) / float(segments)
		var in0 := Vector3(cos(a0) * inner_r, height, sin(a0) * inner_r)
		var out0 := Vector3(cos(a0) * outer_r, height, sin(a0) * outer_r)
		var in1 := Vector3(cos(a1) * inner_r, height, sin(a1) * inner_r)
		var out1 := Vector3(cos(a1) * outer_r, height, sin(a1) * outer_r)
		st.add_vertex(in0)
		st.add_vertex(out0)
		st.add_vertex(out1)
		st.add_vertex(in0)
		st.add_vertex(out1)
		st.add_vertex(in1)
	st.generate_normals()
	return st.commit()


static func create_blade_fin_mesh(length: float, root_width: float = 0.55, tip_width: float = 0.14, thickness: float = 0.14) -> ArrayMesh:
	# Swept diamond-section energy blade extending along +X from 0 to length
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var ht: float = thickness * 0.5
	var hr: float = root_width * 0.5
	var htip: float = tip_width * 0.5

	var r_top := Vector3(0.0, ht, 0.0)
	var r_bot := Vector3(0.0, -ht, 0.0)
	var r_lead := Vector3(0.0, 0.0, -hr)
	var r_trail := Vector3(0.0, 0.0, hr)

	var t_top := Vector3(length, ht * 0.45, 0.0)
	var t_bot := Vector3(length, -ht * 0.45, 0.0)
	var t_lead := Vector3(length + 0.35, 0.0, -htip)
	var t_trail := Vector3(length, 0.0, htip)

	var quads: Array = [
		[r_top, t_top, t_lead, r_lead],
		[r_lead, t_lead, t_bot, r_bot],
		[r_bot, t_bot, t_trail, r_trail],
		[r_trail, t_trail, t_top, r_top],
	]
	for q in quads:
		st.set_uv(Vector2(0.0, 0.0))
		st.add_vertex(q[0])
		st.set_uv(Vector2(1.0, 0.0))
		st.add_vertex(q[1])
		st.set_uv(Vector2(1.0, 1.0))
		st.add_vertex(q[2])
		st.set_uv(Vector2(0.0, 0.0))
		st.add_vertex(q[0])
		st.set_uv(Vector2(1.0, 1.0))
		st.add_vertex(q[2])
		st.set_uv(Vector2(0.0, 1.0))
		st.add_vertex(q[3])

	# Tip cap
	st.add_vertex(t_top)
	st.add_vertex(t_trail)
	st.add_vertex(t_lead)
	st.add_vertex(t_bot)
	st.add_vertex(t_lead)
	st.add_vertex(t_trail)

	st.generate_normals()
	return st.commit()


static func _get_hit_wav() -> AudioStreamWAV:
	if _cached_hit_wav == null:
		_cached_hit_wav = _synth_wav(0.18, 220.0, 72.0, 0.45, true)
	return _cached_hit_wav


static func _get_warn_wav() -> AudioStreamWAV:
	if _cached_warn_wav == null:
		_cached_warn_wav = _synth_wav(0.14, 880.0, 1180.0, 0.04, false)
	return _cached_warn_wav


static func _get_mech_wav() -> AudioStreamWAV:
	if _cached_mech_wav == null:
		_cached_mech_wav = _synth_wav(0.22, 130.0, 44.0, 0.30, true)
	return _cached_mech_wav


static func _synth_wav(duration: float, start_hz: float, end_hz: float, noise_mix: float, punchy: bool) -> AudioStreamWAV:
	var rate: int = 22050
	var count: int = int(duration * float(rate))
	var data := PackedByteArray()
	data.resize(count * 2)
	var phase: float = 0.0
	var seed_val: int = 1337
	for i in range(count):
		var t: float = float(i) / float(max(count - 1, 1))
		var freq: float = lerpf(start_hz, end_hz, t)
		phase += TAU * freq / float(rate)
		seed_val = (seed_val * 1103515245 + 12345) & 0x7fffffff
		var noise: float = (float(seed_val % 2000) / 1000.0) - 1.0
		var tone: float = sin(phase) * (1.0 - noise_mix) + noise * noise_mix
		var env: float = pow(1.0 - t, 1.8 if punchy else 0.7) * minf(1.0, t * 28.0)
		var sample: int = clampi(int(tone * env * 22000.0), -32767, 32767)
		data[i * 2] = sample & 0xFF
		data[i * 2 + 1] = (sample >> 8) & 0xFF

	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = rate
	wav.stereo = false
	wav.data = data
	return wav
