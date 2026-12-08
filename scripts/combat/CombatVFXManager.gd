class_name CombatVFXManager
extends Node3D
## Object-pooled Battle Race Combat VFX & Hitstop Manager (Addition #1):
## - Impact explosions (expanding plasma flash + shockwave torus)
## - Electrical sparks (pooled GPUParticles3D burst + crackling 3D lightning arcs)
## - Energy blade slash crescent & EMP shock dome
## - Emits damage_feedback_event for floating damage numbers

signal damage_feedback_event(world_pos: Vector3, text: String, color: Color, is_big: bool)

const SHADER_BEAM: Shader = preload("res://shaders/npr/npr_plasma_beam.gdshader")
const SHADER_SHIELD: Shader = preload("res://shaders/npr/npr_energy_shield.gdshader")

var _explosion_pool: Array[Dictionary] = []
var _pool_cursor: int = 0
var _pool_size: int = 14
var _particles_scale: float = 1.0

var _active_transient_meshes: Array[Dictionary] = []
var _hitstop_end_usec: int = 0

var _mat_spark: StandardMaterial3D
var _mat_beam: ShaderMaterial
var _mat_emp: ShaderMaterial


func _ready() -> void:
	add_to_group("combat_vfx_manager")
	process_mode = Node.PROCESS_MODE_ALWAYS
	_init_materials()
	_init_pool()


func set_quality_mobile_balanced(mobile_balanced: bool) -> void:
	_particles_scale = 0.55 if mobile_balanced else 1.0


func _init_materials() -> void:
	_mat_spark = StandardMaterial3D.new()
	_mat_spark.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mat_spark.albedo_color = Color(0.55, 0.96, 1.0, 1.0)
	_mat_spark.blend_mode = BaseMaterial3D.BLEND_MODE_ADD

	_mat_beam = ShaderMaterial.new()
	_mat_beam.shader = SHADER_BEAM

	_mat_emp = ShaderMaterial.new()
	_mat_emp.shader = SHADER_SHIELD
	_mat_emp.set_shader_parameter("shield_color", Color(0.68, 0.25, 1.0, 1.0))
	_mat_emp.set_shader_parameter("hit_flash", 0.55)


func _init_pool() -> void:
	var sphere := SphereMesh.new()
	sphere.radius = 0.45
	sphere.height = 0.90

	var ring := TorusMesh.new()
	ring.inner_radius = 0.52
	ring.outer_radius = 0.68

	var spark_box := BoxMesh.new()
	spark_box.size = Vector3(0.07, 0.07, 0.34)
	spark_box.material = _mat_spark

	var p_mat := ParticleProcessMaterial.new()
	p_mat.spread = 180.0
	p_mat.initial_velocity_min = 6.0
	p_mat.initial_velocity_max = 14.0
	p_mat.gravity = Vector3(0.0, -14.0, 0.0)
	p_mat.scale_min = 0.45
	p_mat.scale_max = 1.15

	for i in range(_pool_size):
		var root := Node3D.new()
		root.visible = false
		add_child(root)

		var core := MeshInstance3D.new()
		core.mesh = sphere
		core.material_override = _mat_spark
		root.add_child(core)

		var shock := MeshInstance3D.new()
		shock.mesh = ring
		shock.material_override = _mat_beam
		root.add_child(shock)

		var sparks := GPUParticles3D.new()
		sparks.one_shot = true
		sparks.explosiveness = 0.95
		sparks.amount = 18
		sparks.lifetime = 0.28
		sparks.process_material = p_mat
		sparks.draw_pass_1 = spark_box
		root.add_child(sparks)

		# 3 jagged 3D electric arc bolts
		var arcs := Node3D.new()
		root.add_child(arcs)
		for a in range(3):
			var bolt := MeshInstance3D.new()
			var b_mesh := BoxMesh.new()
			b_mesh.size = Vector3(0.06, 0.06, 1.35)
			bolt.mesh = b_mesh
			bolt.material_override = _mat_beam
			bolt.rotation = Vector3(float(a) * 1.1, float(a) * 2.1, float(a) * 0.8)
			arcs.add_child(bolt)

		_explosion_pool.append({
			"root": root,
			"core": core,
			"shock": shock,
			"sparks": sparks,
			"arcs": arcs,
			"timer": 0.0,
			"duration": 0.26,
			"max_scale": 1.0,
		})


func spawn_impact_explosion(world_pos: Vector3, is_heavy: bool = false) -> void:
	var item: Dictionary = _explosion_pool[_pool_cursor]
	_pool_cursor = (_pool_cursor + 1) % _pool_size

	var root: Node3D = item["root"]
	var sparks: GPUParticles3D = item["sparks"]
	root.global_position = world_pos
	root.visible = true
	root.scale = Vector3.ONE * (0.45 if not is_heavy else 0.7)
	item["duration"] = 0.30 if is_heavy else 0.22
	item["timer"] = float(item["duration"])
	item["max_scale"] = 2.45 if is_heavy else 1.55

	var arcs: Node3D = item["arcs"]
	arcs.rotation = Vector3(randf() * TAU, randf() * TAU, randf() * TAU)

	sparks.amount_ratio = _particles_scale
	sparks.restart()
	sparks.emitting = true


func spawn_slash_wave(origin: Vector3, forward_dir: Vector3) -> void:
	var wave := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 1.45
	torus.outer_radius = 2.15
	wave.mesh = torus
	wave.material_override = _mat_beam
	add_child(wave)
	wave.global_position = origin
	var f_flat := Vector3(forward_dir.x, 0.0, forward_dir.z).normalized()
	if f_flat.length_squared() > 0.01:
		wave.global_basis = Basis.looking_at(f_flat, Vector3.UP)
	wave.scale = Vector3(0.6, 0.2, 0.6)
	_active_transient_meshes.append({
		"node": wave,
		"timer": 0.22,
		"duration": 0.22,
		"target_scale": Vector3(1.55, 0.25, 1.55),
	})


func spawn_emp_dome(origin: Vector3, max_radius: float = 8.5) -> void:
	var dome := MeshInstance3D.new()
	var sph := SphereMesh.new()
	sph.radius = 1.0
	sph.height = 2.0
	dome.mesh = sph
	dome.material_override = _mat_emp
	add_child(dome)
	dome.global_position = origin
	dome.scale = Vector3.ONE * 0.8
	_active_transient_meshes.append({
		"node": dome,
		"timer": 0.36,
		"duration": 0.36,
		"target_scale": Vector3.ONE * max_radius,
	})


func emit_damage_popup(world_pos: Vector3, text: String, col: Color, is_big: bool = false) -> void:
	damage_feedback_event.emit(world_pos, text, col, is_big)


func trigger_hitstop(duration_sec: float = 0.038) -> void:
	Engine.time_scale = 0.14
	_hitstop_end_usec = Time.get_ticks_usec() + int(duration_sec * 1000000.0)


func _process(dt: float) -> void:
	if _hitstop_end_usec > 0 and Time.get_ticks_usec() >= _hitstop_end_usec:
		_hitstop_end_usec = 0
		Engine.time_scale = 1.0

	for item: Dictionary in _explosion_pool:
		var t: float = float(item["timer"])
		if t <= 0.0:
			continue
		t -= dt
		item["timer"] = t
		var root: Node3D = item["root"]
		if t <= 0.0:
			root.visible = false
			continue
		var dur: float = maxf(float(item["duration"]), 0.01)
		var prog: float = 1.0 - (t / dur)
		var s: float = lerpf(0.35, float(item["max_scale"]), prog)
		root.scale = Vector3.ONE * s
		var core: MeshInstance3D = item["core"]
		core.scale = Vector3.ONE * maxf(0.05, 1.0 - prog)

	for idx in range(_active_transient_meshes.size() - 1, -1, -1):
		var tm: Dictionary = _active_transient_meshes[idx]
		var rem: float = float(tm["timer"]) - dt
		tm["timer"] = rem
		var node: Node3D = tm["node"]
		if rem <= 0.0 or not is_instance_valid(node):
			if is_instance_valid(node):
				node.queue_free()
			_active_transient_meshes.remove_at(idx)
		else:
			var prog: float = 1.0 - (rem / maxf(float(tm["duration"]), 0.01))
			node.scale = node.scale.lerp(tm["target_scale"], clampf(prog * 1.4, 0.0, 1.0))

