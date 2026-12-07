class_name CombatController
extends Node
## Shared Battle Race Combat System for Hero & AI Rivals (Additions #1 & #5):
## - Plasma Beam (LMB): Forward cone target-lock, continuous crackling cyan beam, electric spark impacts & knockback surge
## - Plasma Blade Slash (Q): Close-range wide slash arc, hitstop, heavy knockback
## - Hex Energy Shield (E): Translucent hex dome blocking incoming attacks with golden ripple flash
## - EMP Burst (F): Stack-based shockwave stripping shields and disrupting nearby rivals
## - Anti-stunlock knockback immunity & fair shield-protected recovery on 0 HP

signal hp_changed(current_hp: float, max_hp: float)
signal energy_changed(current_en: float, max_en: float)
signal target_locked_changed(new_target: Node3D)

const SHADER_SHIELD: Shader = preload("res://shaders/npr/npr_energy_shield.gdshader")
const SHADER_BEAM: Shader = preload("res://shaders/npr/npr_plasma_beam.gdshader")

@export var is_player: bool = false
@export var max_hp: float = 100.0
@export var max_energy: float = 100.0
@export var energy_regen_per_sec: float = 17.5
@export var beam_range: float = 28.0
@export var shield_tint: Color = Color(0.12, 0.90, 1.0, 1.0)

var hp: float = 100.0
var ghost_hp: float = 100.0
var energy: float = 100.0
var emp_charges: int = 2

# Cooldowns & timers (inspected directly by EsportsHUD & Mobile Ability Arc)
var blade_cd_max: float = 1.8
var blade_cd: float = 0.0
var shield_cd_max: float = 7.5
var shield_cd: float = 0.0
var shield_active_timer: float = 0.0
var emp_cd_max: float = 4.0
var emp_cd: float = 0.0

var locked_target: Node3D = null
var is_firing_beam: bool = false
var incoming_lock_warning_timer: float = 0.0

var _owner_body: CharacterBody3D = null
var _vfx_mgr: CombatVFXManager = null
var _shield_dome: MeshInstance3D = null
var _shield_mat: ShaderMaterial = null
var _shield_flash: float = 0.0
var _beam_mesh: MeshInstance3D = null
var _muzzle_charge_glow: MeshInstance3D = null

var _beam_tick_accum: float = 0.0
var _beam_tick_counter: int = 0
var _kb_immunity_timer: float = 0.0
var _slow_debuff_timer: float = 0.0


func _ready() -> void:
	_owner_body = get_parent() as CharacterBody3D
	hp = max_hp
	ghost_hp = max_hp
	energy = max_energy
	_setup_shield_and_beam_visuals()


func _setup_shield_and_beam_visuals() -> void:
	if _owner_body == null:
		return

	# Hex Energy Shield Dome attached to runner
	_shield_dome = MeshInstance3D.new()
	var sph := SphereMesh.new()
	sph.radius = 1.15
	sph.height = 2.30
	_shield_dome.mesh = sph
	_shield_mat = ShaderMaterial.new()
	_shield_mat.shader = SHADER_SHIELD
	_shield_mat.set_shader_parameter("shield_color", shield_tint)
	_shield_dome.material_override = _shield_mat
	_shield_dome.position = Vector3(0.0, 1.05, 0.0)
	_shield_dome.visible = false
	_owner_body.call_deferred("add_child", _shield_dome)

	# Telegraph muzzle orb (used when AI charges an attack or player fires beam)
	_muzzle_charge_glow = MeshInstance3D.new()
	var m_sph := SphereMesh.new()
	m_sph.radius = 0.24
	m_sph.height = 0.48
	_muzzle_charge_glow.mesh = m_sph
	var beam_mat := ShaderMaterial.new()
	beam_mat.shader = SHADER_BEAM
	_muzzle_charge_glow.material_override = beam_mat
	_muzzle_charge_glow.top_level = true
	_muzzle_charge_glow.visible = false
	_owner_body.call_deferred("add_child", _muzzle_charge_glow)

	# Crackling Electric Plasma Beam Cylinder (top-level stretched from hand to locked rival!)
	_beam_mesh = MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.14
	cyl.bottom_radius = 0.20
	cyl.height = 1.0
	cyl.radial_segments = 10
	_beam_mesh.mesh = cyl
	_beam_mesh.material_override = beam_mat
	_beam_mesh.top_level = true
	_beam_mesh.visible = false
	_owner_body.call_deferred("add_child", _beam_mesh)


func _get_vfx() -> CombatVFXManager:
	if _vfx_mgr == null or not is_instance_valid(_vfx_mgr):
		_vfx_mgr = get_tree().get_first_node_in_group("combat_vfx_manager") as CombatVFXManager
	return _vfx_mgr


func step_combat(dt: float, forward_dir: Vector3, wants_beam: bool) -> void:
	if _owner_body == null or dt <= 0.0:
		return

	# Smooth ghost HP burn-down bar decay
	if ghost_hp > hp:
		ghost_hp = move_toward(ghost_hp, hp, 38.0 * dt)
	else:
		ghost_hp = hp

	if blade_cd > 0.0:
		blade_cd = maxf(0.0, blade_cd - dt)
	if shield_cd > 0.0:
		shield_cd = maxf(0.0, shield_cd - dt)
	if emp_cd > 0.0:
		emp_cd = maxf(0.0, emp_cd - dt)
	if _kb_immunity_timer > 0.0:
		_kb_immunity_timer = maxf(0.0, _kb_immunity_timer - dt)
	if _slow_debuff_timer > 0.0:
		_slow_debuff_timer = maxf(0.0, _slow_debuff_timer - dt)
	if incoming_lock_warning_timer > 0.0:
		incoming_lock_warning_timer = maxf(0.0, incoming_lock_warning_timer - dt)

	if shield_active_timer > 0.0:
		shield_active_timer = maxf(0.0, shield_active_timer - dt)
		if _shield_dome != null:
			_shield_dome.visible = shield_active_timer > 0.0
			_shield_dome.rotation.y += dt * 1.4
		if _shield_flash > 0.0:
			_shield_flash = maxf(0.0, _shield_flash - dt * 4.5)
			_shield_mat.set_shader_parameter("hit_flash", _shield_flash)
	elif _shield_dome != null and _shield_dome.visible:
		_shield_dome.visible = false

	# Update forward cone target lock
	var new_target: Node3D = _acquire_forward_target(forward_dir)
	if new_target != locked_target:
		locked_target = new_target
		target_locked_changed.emit(locked_target)

	if locked_target != null and locked_target.has_node("CombatController"):
		var t_cc := locked_target.get_node("CombatController") as CombatController
		t_cc.incoming_lock_warning_timer = 0.25

	# Channel Plasma Beam (LMB)
	if wants_beam and energy >= 5.0 and locked_target != null and is_instance_valid(locked_target):
		is_firing_beam = true
		energy = maxf(0.0, energy - 24.0 * dt)
		energy_changed.emit(energy, max_energy)
		_update_beam_geometry(locked_target)

		if _owner_body.has_method("notify_attack_pose"):
			_owner_body.call("notify_attack_pose", false)

		_beam_tick_accum += dt
		if _beam_tick_accum >= 0.16:
			_beam_tick_accum = 0.0
			_beam_tick_counter += 1
			var do_kb: bool = (_beam_tick_counter % 3 == 0)
			var hit_pos: Vector3 = _get_actor_torso_pos(locked_target)
			var beam_dir: Vector3 = (hit_pos - _owner_body.global_position).normalized()
			var kb_vec: Vector3 = (beam_dir * 7.5 + Vector3.UP * 2.2) if do_kb else Vector3.ZERO
			_deliver_hit(locked_target, 11.0, kb_vec, hit_pos, do_kb)
	else:
		is_firing_beam = false
		_beam_tick_accum = 0.0
		if _beam_mesh != null:
			_beam_mesh.visible = false
		if _muzzle_charge_glow != null and not _owner_body.get("_is_telegraphing_attack"):
			_muzzle_charge_glow.visible = false

	# Passive energy regeneration when not channeling beam
	if not is_firing_beam and energy < max_energy:
		energy = minf(max_energy, energy + energy_regen_per_sec * dt)
		energy_changed.emit(energy, max_energy)


func set_telegraph_glow(active: bool) -> void:
	if _muzzle_charge_glow != null:
		_muzzle_charge_glow.visible = active
		if active:
			_muzzle_charge_glow.global_position = _get_actor_muzzle_pos(_owner_body)


func try_blade_slash(forward_dir: Vector3) -> bool:
	if blade_cd > 0.0 or energy < 16.0 or _owner_body == null:
		return false
	blade_cd = blade_cd_max
	energy = maxf(0.0, energy - 16.0)
	energy_changed.emit(energy, max_energy)

	if _owner_body.has_method("notify_attack_pose"):
		_owner_body.call("notify_attack_pose", true)

	var vfx := _get_vfx()
	var origin: Vector3 = _owner_body.global_position + Vector3(0.0, 1.05, 0.0)
	if vfx != null:
		vfx.spawn_slash_wave(origin + forward_dir * 1.1, forward_dir)

	var hit_any: bool = false
	for node: Node in get_tree().get_nodes_in_group("combat_racer"):
		if node == _owner_body or not (node is Node3D):
			continue
		var target := node as Node3D
		var to_t: Vector3 = target.global_position - _owner_body.global_position
		var dist: float = to_t.length()
		if dist <= 4.4 and to_t.normalized().dot(forward_dir) > 0.15:
			var hit_pos: Vector3 = _get_actor_torso_pos(target)
			var kb: Vector3 = to_t.normalized() * 12.5 + Vector3.UP * 3.2
			_deliver_hit(target, 26.0, kb, hit_pos, true)
			hit_any = true

	if hit_any and is_player and vfx != null:
		vfx.trigger_hitstop(0.038)
	return true


func try_activate_shield() -> bool:
	if shield_cd > 0.0 or shield_active_timer > 0.0 or energy < 20.0:
		return false
	shield_cd = shield_cd_max
	shield_active_timer = 3.0
	energy = maxf(0.0, energy - 20.0)
	energy_changed.emit(energy, max_energy)
	if _shield_dome != null:
		_shield_dome.visible = true
	return true


func force_grant_shield(duration: float = 3.5) -> void:
	shield_active_timer = maxf(shield_active_timer, duration)
	if _shield_dome != null:
		_shield_dome.visible = true


func try_emp_burst() -> bool:
	if emp_cd > 0.0 or emp_charges <= 0 or _owner_body == null:
		return false
	emp_charges -= 1
	emp_cd = emp_cd_max
	var origin: Vector3 = _owner_body.global_position + Vector3(0.0, 1.0, 0.0)
	var vfx := _get_vfx()
	if vfx != null:
		vfx.spawn_emp_dome(origin, 9.0)

	if is_player and _owner_body.get("camera_rig") != null:
		(_owner_body.get("camera_rig") as CameraRig).add_trauma(0.45)

	for node: Node in get_tree().get_nodes_in_group("combat_racer"):
		if node == _owner_body or not (node is Node3D):
			continue
		var target := node as Node3D
		var to_t: Vector3 = target.global_position - _owner_body.global_position
		if to_t.length() <= 9.0:
			var t_cc := target.get_node_or_null("CombatController") as CombatController
			if t_cc != null:
				t_cc.shield_active_timer = 0.0 # EMP strips active shields!
				t_cc._slow_debuff_timer = 2.4
			var kb: Vector3 = (to_t.normalized() if to_t.length_squared() > 0.01 else Vector3.RIGHT) * 9.5 + Vector3.UP * 2.5
			_deliver_hit(target, 20.0, kb, _get_actor_torso_pos(target), true, "EMP -20")
	return true


func get_speed_multiplier() -> float:
	return 0.72 if _slow_debuff_timer > 0.0 else 1.0


func is_shielded() -> bool:
	return shield_active_timer > 0.0


func receive_hit(damage: float, knockback_vec: Vector3, hit_pos: Vector3, is_heavy: bool, popup_override: String = "") -> void:
	var vfx := _get_vfx()
	if vfx != null:
		vfx.spawn_impact_explosion(hit_pos, is_heavy)

	if is_shielded():
		_shield_flash = 1.0
		if _shield_mat != null:
			_shield_mat.set_shader_parameter("hit_flash", 1.0)
		if vfx != null:
			vfx.emit_damage_popup(hit_pos + Vector3(0, 0.5, 0), "SHIELDED", Color(0.25, 0.95, 1.0), false)
		return

	hp = maxf(0.0, hp - damage)
	hp_changed.emit(hp, max_hp)

	var popup_txt: String = popup_override if not popup_override.is_empty() else ("-%d" % int(round(damage)))
	var popup_col: Color = Color(1.0, 0.34, 0.38) if is_player else (Color(1.0, 0.88, 0.22) if is_heavy else Color(0.32, 0.96, 1.0))
	if vfx != null:
		vfx.emit_damage_popup(hit_pos + Vector3(0, 0.45, 0), popup_txt, popup_col, is_heavy)

	var applied_kb := Vector3.ZERO
	if knockback_vec.length_squared() > 0.01 and _kb_immunity_timer <= 0.0:
		_kb_immunity_timer = 0.65
		applied_kb = knockback_vec

	if _owner_body != null and _owner_body.has_method("on_combat_damaged"):
		_owner_body.call("on_combat_damaged", damage, applied_kb)

	if hp <= 0.0:
		# Fair non-camping Battle Race overload reset: restore HP + brief protective shield
		hp = max_hp
		ghost_hp = max_hp
		hp_changed.emit(hp, max_hp)
		force_grant_shield(2.2)
		if vfx != null:
			vfx.emit_damage_popup(hit_pos + Vector3(0, 0.8, 0), "OVERLOAD!", Color(1.0, 0.45, 0.15), true)


func _deliver_hit(target: Node3D, dmg: float, kb: Vector3, hit_pos: Vector3, is_heavy: bool, label_override: String = "") -> void:
	var t_cc := target.get_node_or_null("CombatController") as CombatController
	if t_cc != null:
		t_cc.receive_hit(dmg, kb, hit_pos, is_heavy, label_override)
	if is_player and _owner_body != null and _owner_body.get("camera_rig") != null:
		(_owner_body.get("camera_rig") as CameraRig).add_trauma(0.26 if is_heavy else 0.09, kb)


func _acquire_forward_target(forward_dir: Vector3) -> Node3D:
	if _owner_body == null:
		return null
	var best: Node3D = null
	var best_score: float = -INF
	var origin: Vector3 = _owner_body.global_position
	var fwd_flat := Vector3(forward_dir.x, 0.0, forward_dir.z).normalized()
	if fwd_flat.length_squared() < 0.001:
		fwd_flat = Vector3.FORWARD

	for node: Node in get_tree().get_nodes_in_group("combat_racer"):
		if node == _owner_body or not (node is Node3D):
			continue
		var cand := node as Node3D
		var delta: Vector3 = cand.global_position - origin
		var dist: float = delta.length()
		if dist < 1.0 or dist > beam_range:
			continue
		var dir_flat := Vector3(delta.x, 0.0, delta.z).normalized()
		var align: float = fwd_flat.dot(dir_flat)
		if align < 0.52:
			continue
		var score: float = align * 24.0 - dist * 0.55
		if score > best_score:
			best_score = score
			best = cand
	return best


func _update_beam_geometry(target: Node3D) -> void:
	if _beam_mesh == null or _owner_body == null:
		return
	var start_pos: Vector3 = _get_actor_muzzle_pos(_owner_body)
	var end_pos: Vector3 = _get_actor_torso_pos(target)
	var diff: Vector3 = end_pos - start_pos
	var len: float = diff.length()
	if len < 0.25:
		_beam_mesh.visible = false
		return

	_beam_mesh.visible = true
	var mid: Vector3 = (start_pos + end_pos) * 0.5
	var up_dir: Vector3 = diff.normalized()
	var side_ref: Vector3 = Vector3.RIGHT if absf(up_dir.dot(Vector3.UP)) > 0.92 else Vector3.UP
	var x_axis: Vector3 = side_ref.cross(up_dir).normalized()
	var z_axis: Vector3 = x_axis.cross(up_dir).normalized()
	_beam_mesh.global_transform = Transform3D(Basis(x_axis, up_dir * len, z_axis), mid)

	if _muzzle_charge_glow != null:
		_muzzle_charge_glow.visible = true
		_muzzle_charge_glow.global_position = start_pos


func _get_actor_muzzle_pos(actor: Node3D) -> Vector3:
	if actor.has_method("get_weapon_muzzle_pos"):
		return actor.call("get_weapon_muzzle_pos")
	return actor.global_position + Vector3(0.3, 1.15, -0.3)


func _get_actor_torso_pos(actor: Node3D) -> Vector3:
	if actor.has_method("get_torso_target_pos"):
		return actor.call("get_torso_target_pos")
	return actor.global_position + Vector3(0.0, 1.15, 0.0)

