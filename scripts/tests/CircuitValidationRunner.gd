extends SceneTree
## Automated QA & Validation Runner for Cyber Rift (NeonDistrictCircuit).
## Run with:
##   Godot_v4.7.2-stable_win64_console.exe --headless --path "C:\Users\Surya\source\repos\runner" -s res://scripts/tests/CircuitValidationRunner.gd

const SCENE_PATH := "res://scenes/NeonDistrictCircuit.tscn"

const REQUIRED_OBSTACLE_GROUPS: Array[String] = [
	"obstacle_laser_gate",
	"obstacle_crushing_piston",
	"obstacle_collapsing_road",
	"obstacle_rotating_blades",
	"obstacle_cargo_container",
	"obstacle_electric_floor",
	"obstacle_wallrun_panel",
	"obstacle_mechanical_door",
	"obstacle_falling_structure",
	"obstacle_multi_level_platform",
]

var _failures: Array[String] = []
var _passes: Array[String] = []


func _initialize() -> void:
	var user_args: PackedStringArray = OS.get_cmdline_user_args()
	if "--capture-controls" in user_args:
		call_deferred("_run_capture_controls")
	elif "--capture" in user_args:
		call_deferred("_run_capture_showcase")
	else:
		call_deferred("_run_all")


func _pass(msg: String) -> void:
	_passes.append(msg)
	print("[PASS] " + msg)


func _fail(msg: String) -> void:
	_failures.append(msg)
	printerr("[FAIL] " + msg)


func _step_physics(frames: int) -> void:
	for _i in range(frames):
		await physics_frame


func _run_all() -> void:
	print("=== Cyber Rift CircuitValidationRunner START ===")
	var packed := load(SCENE_PATH) as PackedScene
	if packed == null:
		_fail("Failed to load " + SCENE_PATH)
		quit(1)
		return

	var scene := packed.instantiate()
	root.add_child(scene)
	current_scene = scene

	# Let _ready() and call_deferred() (AI rivals, RaceManager) initialize cleanly.
	await _step_physics(10)

	var player := scene.get_node_or_null("Player") as PlayerController
	var spline := scene.get_node_or_null("TrackSpline") as TrackSpline
	var race_mgr := scene.get_node_or_null("RaceManager") as RaceManager
	var cam_panel := scene.get_node_or_null("CameraSettingsPanel")

	if player == null or player.camera_rig == null:
		_fail("Player or CameraRig missing in NeonDistrictCircuit.tscn")
		quit(1)
		return

	if cam_panel != null:
		_pass("CameraSettingsPanel wired into NeonDistrictCircuit.tscn")
	else:
		_fail("CameraSettingsPanel missing from NeonDistrictCircuit.tscn")

	# 1. Camera Stability Tests
	await _test_camera_stability(player)

	# 1b. Auto-Run Forward & Left/Right Touch Steering Tests
	await _test_autorun_and_steering(player, spline, race_mgr)

	# 2. All 10 Obstacles: Existence, Bounds Match & Real Interaction
	await _test_all_obstacles(scene, player)

	# 3. AI Rival Circuit Navigation & Stuck Check
	await _test_ai_rivals(race_mgr, spline, player)

	print("=== Cyber Rift CircuitValidationRunner SUMMARY ===")
	print("PASSED: %d | FAILED: %d" % [_passes.size(), _failures.size()])
	if _failures.size() > 0:
		for f in _failures:
			printerr("  -> " + f)
		quit(1)
	else:
		print("ALL VALIDATION CHECKS PASSED!")
		quit(0)


func _test_camera_stability(player: PlayerController) -> void:
	print("--- [1/3] Camera Stability Validation ---")
	var cam: CameraRig = player.camera_rig
	var dt: float = 1.0 / 60.0

	# Verify settings API properties
	var settings: Dictionary = cam.get_camera_settings()
	var has_all_keys: bool = (
		settings.has("mouse_sensitivity")
		and settings.has("touch_sensitivity")
		and settings.has("follow_smoothing")
		and settings.has("shake_intensity")
	)
	if has_all_keys:
		_pass("CameraRig settings API present: " + str(settings))
	else:
		_fail("CameraRig settings API missing keys: " + str(settings))

	# Lock player controls so scripted camera tests run deterministically
	player.set_controls_locked(true)
	cam.snap_violation_count = 0
	cam.shake_intensity = 0.75
	cam._clear_shake()

	var max_idle_shake: float = 0.0
	var states_to_test: Array = [
		{"name": "IDLE", "state": MovementStateMachine.State.IDLE, "vel": Vector3.ZERO, "lat": 0.0, "boost": false},
		{"name": "RUN", "state": MovementStateMachine.State.RUN, "vel": Vector3(0.0, 0.0, -14.0), "lat": 3.5, "boost": false},
		{"name": "JUMP", "state": MovementStateMachine.State.AIR, "vel": Vector3(0.0, 8.5, -13.0), "lat": 1.0, "boost": false},
		{"name": "SLIDE", "state": MovementStateMachine.State.SLIDE, "vel": Vector3(0.0, 0.0, -15.5), "lat": -2.5, "boost": false},
		{"name": "WALLRUN", "state": MovementStateMachine.State.WALLRUN, "vel": Vector3(0.0, -0.5, -15.0), "lat": 4.0, "boost": false},
		{"name": "COMBAT", "state": MovementStateMachine.State.RUN, "vel": Vector3(0.0, 0.0, -13.5), "lat": -3.0, "boost": true},
	]

	for cfg: Dictionary in states_to_test:
		var st: int = int(cfg["state"])
		var vel: Vector3 = cfg["vel"]
		var lat: float = float(cfg["lat"])
		var boost: bool = bool(cfg["boost"])
		var state_max_shake: float = 0.0

		for i in range(24):
			if cfg["name"] == "JUMP":
				vel.y = lerpf(8.5, -8.5, float(i) / 23.0)
			if cfg["name"] == "COMBAT" and i == 10:
				# Sub-threshold micro-trauma (< 0.13) must NOT produce shake
				cam.add_trauma(0.10, Vector3.RIGHT)
			cam.update_camera(dt, st, vel, lat, boost)
			var mag: float = Vector2(cam.camera.h_offset, cam.camera.v_offset).length()
			state_max_shake = maxf(state_max_shake, mag)
			max_idle_shake = maxf(max_idle_shake, mag)

		if state_max_shake <= 0.0001:
			_pass("Camera %s: ZERO random shake (max_offset=%.5f)" % [cfg["name"], state_max_shake])
		else:
			_fail("Camera %s had unexpected shake without heavy impact (max_offset=%.5f)" % [cfg["name"], state_max_shake])

	# Heavy impact shake test: must trigger bounded shake (<= 0.125m) and decay cleanly to 0
	cam.add_trauma(0.85, Vector3(1.0, 0.2, 0.0))
	var peak_impact_shake: float = 0.0
	for _i in range(45):
		cam.update_camera(dt, MovementStateMachine.State.RUN, Vector3(0.0, 0.0, -12.0), 0.0, false)
		var mag: float = Vector2(cam.camera.h_offset, cam.camera.v_offset).length()
		peak_impact_shake = maxf(peak_impact_shake, mag)

	var end_impact_shake: float = Vector2(cam.camera.h_offset, cam.camera.v_offset).length()
	if peak_impact_shake > 0.015 and peak_impact_shake <= 0.13 and end_impact_shake <= 0.0001:
		_pass("Camera heavy impact shake bounded & clean decay (peak=%.4fm, end=%.5fm)" % [peak_impact_shake, end_impact_shake])
	else:
		_fail("Camera heavy impact shake failed bounds/decay (peak=%.4fm, end=%.5fm)" % [peak_impact_shake, end_impact_shake])

	if cam.snap_violation_count == 0:
		_pass("Camera snap_violation_count == 0 across all states")
	else:
		_fail("Camera snap_violation_count == %d (expected 0)" % cam.snap_violation_count)

	player.set_controls_locked(false)


func _test_autorun_and_steering(player: PlayerController, spline: TrackSpline, race_mgr: RaceManager) -> void:
	print("--- [1b] Auto-Run Forward & Left/Right Steering Validation ---")
	if spline == null:
		_fail("TrackSpline missing for auto-run test")
		return

	# Ensure race is running and player has NO scripted input & controls unlocked
	if race_mgr != null and race_mgr.state == RaceManager.RaceState.COUNTDOWN:
		race_mgr._countdown_timer = 0.01
		await _step_physics(6)

	player.clear_scripted_input()
	player.set_controls_locked(false)
	player.auto_run_on_circuit = true
	player.set_touch_steer(0.0)
	var start_f: Dictionary = spline.sample_track(4.0)
	player.global_position = start_f["pos"] + Vector3(0.0, 0.35, 0.0)
	player.velocity = Vector3.ZERO
	await _step_physics(4)

	var d_start: float = spline.get_closest_offset(player.global_position)
	var loop_len: float = spline.loop_length
	var prev_d: float = d_start
	var dist_traveled: float = 0.0

	# 4 seconds (240 frames) with ZERO forward input
	for _i in range(240):
		await physics_frame
		var cur_d: float = spline.get_closest_offset(player.global_position)
		var dd: float = cur_d - prev_d
		if dd < -loop_len * 0.5:
			dd += loop_len
		elif dd > loop_len * 0.5:
			dd -= loop_len
		dist_traveled += dd
		prev_d = cur_d

	if dist_traveled > 40.0:
		_pass("Auto-run with ZERO forward input advanced %.1fm in 4.0s (> 40.0m required)" % dist_traveled)
	else:
		_fail("Auto-run with ZERO forward input only advanced %.1fm in 4.0s (expected > 40.0m)" % dist_traveled)

	# Test Left steering via set_touch_steer(-1.0)
	var base_f: Dictionary = spline.sample_track(12.0)
	player.global_position = base_f["pos"] + Vector3(0.0, 0.35, 0.0)
	player.velocity = base_f["forward"] * 10.0
	player.set_touch_steer(-1.0)
	await _step_physics(25)
	var cur_d_left: float = spline.get_closest_offset(player.global_position)
	var samp_left: Dictionary = spline.sample_track(cur_d_left)
	var lateral_left: float = (player.global_position - samp_left["pos"]).dot(samp_left["right"])

	# Test Right steering via set_touch_steer(+1.0)
	player.global_position = base_f["pos"] + Vector3(0.0, 0.35, 0.0)
	player.velocity = base_f["forward"] * 10.0
	player.set_touch_steer(1.0)
	await _step_physics(25)
	var cur_d_right: float = spline.get_closest_offset(player.global_position)
	var samp_right: Dictionary = spline.sample_track(cur_d_right)
	var lateral_right: float = (player.global_position - samp_right["pos"]).dot(samp_right["right"])

	player.set_touch_steer(0.0)

	if lateral_left < -0.5 and lateral_right > 0.5:
		_pass("Touch steering verified: left=%.2fm, right=+%.2fm" % [lateral_left, lateral_right])
	else:
		_fail("Touch steering failed: left=%.2fm (expected < -0.5), right=%.2fm (expected > 0.5)" % [lateral_left, lateral_right])


func _collect_mesh_aabb(node: Node3D) -> AABB:
	var has_aabb: bool = false
	var combined := AABB()
	var stack: Array[Node] = [node]
	while not stack.is_empty():
		var cur: Node = stack.pop_back()
		if cur is MeshInstance3D:
			var mi := cur as MeshInstance3D
			if mi.mesh != null:
				var local_aabb: AABB = mi.mesh.get_aabb()
				var world_aabb: AABB = mi.global_transform * local_aabb
				if not has_aabb:
					combined = world_aabb
					has_aabb = true
				else:
					combined = combined.merge(world_aabb)
		for child in cur.get_children():
			stack.append(child)
	return combined


func _shape_local_aabb(shape: Shape3D) -> AABB:
	if shape is BoxShape3D:
		var s: Vector3 = (shape as BoxShape3D).size
		return AABB(-s * 0.5, s)
	if shape is CylinderShape3D:
		var c := shape as CylinderShape3D
		var s := Vector3(c.radius * 2.0, c.height, c.radius * 2.0)
		return AABB(-s * 0.5, s)
	if shape is CapsuleShape3D:
		var cap := shape as CapsuleShape3D
		var s := Vector3(cap.radius * 2.0, cap.height, cap.radius * 2.0)
		return AABB(-s * 0.5, s)
	if shape is SphereShape3D:
		var r: float = (shape as SphereShape3D).radius
		var s := Vector3(r * 2.0, r * 2.0, r * 2.0)
		return AABB(-s * 0.5, s)
	if shape is ConvexPolygonShape3D:
		var pts: PackedVector3Array = (shape as ConvexPolygonShape3D).points
		if pts.is_empty():
			return AABB()
		var aabb := AABB(pts[0], Vector3.ZERO)
		for p in pts:
			aabb = aabb.expand(p)
		return aabb
	return AABB(Vector3(-0.5, -0.5, -0.5), Vector3.ONE)


func _collect_collision_aabb(node: Node3D) -> Dictionary:
	var has_aabb: bool = false
	var combined := AABB()
	var count: int = 0
	var stack: Array[Node] = [node]
	while not stack.is_empty():
		var cur: Node = stack.pop_back()
		if cur is CollisionShape3D:
			var cs := cur as CollisionShape3D
			if cs.shape != null:
				count += 1
				var local_aabb: AABB = _shape_local_aabb(cs.shape)
				var world_aabb: AABB = cs.global_transform * local_aabb
				if not has_aabb:
					combined = world_aabb
					has_aabb = true
				else:
					combined = combined.merge(world_aabb)
		for child in cur.get_children():
			stack.append(child)
	return {"count": count, "aabb": combined, "valid": has_aabb}


func _test_all_obstacles(scene: Node, player: PlayerController) -> void:
	print("--- [2/3] Obstacle Presence, Bounds & Real Interaction Validation ---")
	player.set_controls_locked(true)
	player.velocity = Vector3.ZERO
	if player.combat != null:
		player.combat.hp = player.combat.max_hp

	# 2a. Existence & Mesh vs Collision Bounds Match for all 10 types
	for grp in REQUIRED_OBSTACLE_GROUPS:
		var nodes: Array[Node] = get_nodes_in_group(grp)
		if nodes.is_empty():
			_fail("Missing obstacle group in scene: " + grp)
			continue
		var obs := nodes[0] as Node3D
		var mesh_aabb: AABB = _collect_mesh_aabb(obs)
		var col_info: Dictionary = _collect_collision_aabb(obs)
		var col_aabb: AABB = col_info["aabb"]
		var col_count: int = int(col_info["count"])
		var mesh_vol: float = mesh_aabb.get_volume()
		var col_vol: float = col_aabb.get_volume()
		var intersects: bool = mesh_aabb.intersects(col_aabb)
		if col_count > 0 and mesh_vol > 0.1 and col_vol > 0.1 and intersects:
			_pass("Obstacle %s (count=%d): mesh_size=%s col_size=%s (colliders=%d)" % [
				grp, nodes.size(), str(mesh_aabb.size.snapped(Vector3(0.1, 0.1, 0.1))),
				str(col_aabb.size.snapped(Vector3(0.1, 0.1, 0.1))), col_count
			])
		else:
			_fail("Obstacle %s bounds mismatch: col_count=%d mesh_vol=%.2f col_vol=%.2f intersects=%s" % [
				grp, col_count, mesh_vol, col_vol, str(intersects)
			])

	# 2b. Real Player Interactions for each of the 10 obstacle types
	await _interact_laser_gate(player)
	await _interact_crushing_piston(player)
	await _interact_collapsing_road(player)
	await _interact_rotating_blades(player)
	await _interact_cargo_container(player)
	await _interact_electric_floor(player)
	await _interact_wallrun_panel(player)
	await _interact_mechanical_door(scene)
	await _interact_falling_structure(player)
	await _interact_multi_level_platform(player)

	player.set_controls_locked(false)


func _reset_player_hp(player: PlayerController) -> void:
	if player.combat != null:
		player.combat.hp = player.combat.max_hp
	player._knockback_vel = Vector3.ZERO
	player.velocity = Vector3.ZERO


func _interact_laser_gate(player: PlayerController) -> void:
	var nodes := get_nodes_in_group("obstacle_laser_gate")
	if nodes.is_empty():
		return
	# Pick a continuous (pulse_cycle_sec == 0) gate if available
	var gate: LaserGateObstacle = nodes[0] as LaserGateObstacle
	for n in nodes:
		if (n as LaserGateObstacle).pulse_cycle_sec <= 0.01:
			gate = n as LaserGateObstacle
			break

	var hit_flag := [false]
	var cb := func(_actor: Node3D, _dmg: float) -> void: hit_flag[0] = true
	gate.actor_hit.connect(cb)

	# Standing player hits laser curtain
	_reset_player_hp(player)
	player.sm.current_state = MovementStateMachine.State.RUN
	player._current_collider_height = player.sm.standing_collider_height
	player._apply_collider_height(player.sm.standing_collider_height)
	var hp_before: float = player.combat.hp if player.combat != null else 100.0
	player.global_position = gate.to_global(Vector3(0.0, 0.15, 0.0))
	await _step_physics(8)
	var hp_after: float = player.combat.hp if player.combat != null else 100.0
	var standing_hit: bool = hit_flag[0] or (hp_after < hp_before)

	# Move away, wait cooldown, then slide underneath (0.9m collider clears 1.18m beam)
	player.global_position = gate.to_global(Vector3(0.0, 0.15, 6.0))
	await _step_physics(45)
	hit_flag[0] = false
	_reset_player_hp(player)
	player.set_controls_locked(false)
	player.sm.current_state = MovementStateMachine.State.SLIDE
	player._slide_timer = 1.0
	player._current_collider_height = player.sm.slide_collider_height
	player._apply_collider_height(player.sm.slide_collider_height)
	player.set_scripted_input(Vector2(0.0, -1.0), false, true, false)
	for _i in range(8):
		player.global_position = gate.to_global(Vector3(0.0, 0.05, 0.0))
		player.velocity = Vector3.ZERO
		await physics_frame
	var slide_cleared: bool = not hit_flag[0]
	player.clear_scripted_input()
	player.set_controls_locked(true)

	gate.actor_hit.disconnect(cb)
	player.sm.current_state = MovementStateMachine.State.IDLE
	player._current_collider_height = player.sm.standing_collider_height
	player._apply_collider_height(player.sm.standing_collider_height)

	if standing_hit and slide_cleared:
		_pass("Interaction LaserGateObstacle: standing hit=%s (hp %.0f->%.0f), slide cleared=%s" % [
			str(standing_hit), hp_before, hp_after, str(slide_cleared)
		])
	else:
		_fail("Interaction LaserGateObstacle failed: standing_hit=%s slide_cleared=%s" % [str(standing_hit), str(slide_cleared)])


func _interact_crushing_piston(player: PlayerController) -> void:
	var nodes := get_nodes_in_group("obstacle_crushing_piston")
	if nodes.is_empty():
		return
	var piston := nodes[0] as CrushingPistonObstacle
	var hit_flag := [false]
	var cb := func(_actor: Node3D, _dmg: float) -> void: hit_flag[0] = true
	piston.actor_hit.connect(cb)

	_reset_player_hp(player)
	var hp_before: float = player.combat.hp if player.combat != null else 100.0
	# Step up to 4.5s (270 frames) so piston cycles through slam
	for _i in range(270):
		player.global_position = piston.to_global(Vector3(0.0, 0.15, 0.0))
		player.velocity = Vector3.ZERO
		await physics_frame
		if hit_flag[0]:
			break

	piston.actor_hit.disconnect(cb)
	var hp_after: float = player.combat.hp if player.combat != null else 100.0
	if hit_flag[0]:
		_pass("Interaction CrushingPistonObstacle: slam damaged player (hp %.0f->%.0f)" % [hp_before, hp_after])
	else:
		_fail("Interaction CrushingPistonObstacle: player was not hit during full cycle")


func _interact_collapsing_road(player: PlayerController) -> void:
	var nodes := get_nodes_in_group("obstacle_collapsing_road")
	if nodes.is_empty():
		return
	var road := nodes[0] as CollapsingRoadObstacle
	_reset_player_hp(player)
	# Step onto deck to trigger collapse
	player.global_position = road.to_global(Vector3(0.0, 0.2, 0.0))
	var saw_warning: bool = false
	var saw_danger: bool = false
	var saw_respawn: bool = false
	for _i in range(320):
		await physics_frame
		if road.telegraph_state == ObstacleBase.TelegraphState.WARNING:
			saw_warning = true
			# Move player clear so it can respawn cleanly
			player.global_position = road.to_global(Vector3(0.0, 0.2, 8.0))
		elif road.telegraph_state == ObstacleBase.TelegraphState.DANGER:
			saw_danger = true
		elif saw_danger and road.telegraph_state == ObstacleBase.TelegraphState.SAFE:
			saw_respawn = true
			break

	if saw_warning and saw_danger and saw_respawn:
		_pass("Interaction CollapsingRoadObstacle: step triggered WARNING -> DANGER (drop) -> SAFE (respawn)")
	else:
		_fail("Interaction CollapsingRoadObstacle failed: warn=%s danger=%s respawn=%s" % [str(saw_warning), str(saw_danger), str(saw_respawn)])


func _interact_rotating_blades(player: PlayerController) -> void:
	var nodes := get_nodes_in_group("obstacle_rotating_blades")
	if nodes.is_empty():
		return
	var blades := nodes[0] as RotatingBladesObstacle
	var hit_flag := [false]
	var cb := func(_actor: Node3D, _dmg: float) -> void: hit_flag[0] = true
	blades.actor_hit.connect(cb)

	_reset_player_hp(player)
	var hp_before: float = player.combat.hp if player.combat != null else 100.0
	# Stand at blade sweep radius (2.4m from hub) and wait for blade to sweep through
	for _i in range(240):
		player.global_position = blades.to_global(Vector3(2.4, 0.15, 0.0))
		player.velocity = Vector3.ZERO
		await physics_frame
		if hit_flag[0]:
			break

	blades.actor_hit.disconnect(cb)
	var hp_after: float = player.combat.hp if player.combat != null else 100.0
	if hit_flag[0]:
		_pass("Interaction RotatingBladesObstacle: sweeping blade hit player (hp %.0f->%.0f)" % [hp_before, hp_after])
	else:
		_fail("Interaction RotatingBladesObstacle: sweeping blade did not hit player")


func _interact_cargo_container(player: PlayerController) -> void:
	var nodes := get_nodes_in_group("obstacle_cargo_container")
	if nodes.is_empty():
		return
	var cargo := nodes[0] as CargoContainerObstacle
	var space := player.get_world_3d().direct_space_state
	# Horizontal ray through container center must hit solid collider
	var from_h: Vector3 = cargo.to_global(Vector3(0.0, 1.1, 6.0))
	var to_h: Vector3 = cargo.to_global(Vector3(0.0, 1.1, 0.0))
	var hit_h: Dictionary = space.intersect_ray(PhysicsRayQueryParameters3D.create(from_h, to_h, 1, [player.get_rid()]))

	# Downward ray onto container roof must support vaulting/landing
	var from_v: Vector3 = cargo.to_global(Vector3(0.0, cargo.container_height + 1.5, 0.0))
	var to_v: Vector3 = cargo.to_global(Vector3(0.0, cargo.container_height - 0.5, 0.0))
	var hit_v: Dictionary = space.intersect_ray(PhysicsRayQueryParameters3D.create(from_v, to_v, 1, [player.get_rid()]))

	if not hit_h.is_empty() and not hit_v.is_empty():
		_pass("Interaction CargoContainerObstacle: solid side collision & vaultable roof confirmed")
	else:
		_fail("Interaction CargoContainerObstacle failed: side_hit=%s roof_hit=%s" % [str(not hit_h.is_empty()), str(not hit_v.is_empty())])


func _interact_electric_floor(player: PlayerController) -> void:
	var nodes := get_nodes_in_group("obstacle_electric_floor")
	if nodes.is_empty():
		return
	var efloor := nodes[0] as ElectricFloorObstacle
	var hit_flag := [false]
	var cb := func(_actor: Node3D, _dmg: float) -> void: hit_flag[0] = true
	efloor.actor_hit.connect(cb)

	_reset_player_hp(player)
	var hp_before: float = player.combat.hp if player.combat != null else 100.0
	for _i in range(260):
		player.global_position = efloor.to_global(Vector3(0.0, 0.15, 0.0))
		player.velocity = Vector3.ZERO
		await physics_frame
		if hit_flag[0]:
			break

	efloor.actor_hit.disconnect(cb)
	var hp_after: float = player.combat.hp if player.combat != null else 100.0
	if hit_flag[0]:
		_pass("Interaction ElectricFloorObstacle: active shock-grid damaged player (hp %.0f->%.0f)" % [hp_before, hp_after])
	else:
		_fail("Interaction ElectricFloorObstacle: player was not shocked during full cycle")


func _interact_wallrun_panel(player: PlayerController) -> void:
	var nodes := get_nodes_in_group("obstacle_wallrun_panel")
	if nodes.is_empty():
		return
	var panel := nodes[0] as WallRunPanelObstacle
	# Place player airborne 0.65m in front of the panel face and steer slightly into the wall while moving forward
	var face_inward_x: float = -panel.side * (panel.panel_thickness * 0.5 + 0.65)
	player.global_position = panel.to_global(Vector3(face_inward_x, panel.elevation + 1.4, 3.0))
	var fwd: Vector3 = -panel.global_transform.basis.z
	var into_wall: Vector3 = panel.global_transform.basis.x * panel.side
	var entered_wallrun: bool = false
	var wall_normal: Vector3 = Vector3.ZERO
	for _i in range(25):
		player.velocity = fwd * 12.0 + into_wall * 5.0
		await physics_frame
		var wn: Vector3 = player._detect_wallrun_surface()
		if wn.length_squared() > 0.5:
			wall_normal = wn
		if player.sm.current_state == MovementStateMachine.State.WALLRUN:
			entered_wallrun = true
			break
	if wall_normal.length_squared() > 0.5 and entered_wallrun:
		_pass("Interaction WallRunPanelObstacle: wallrun_surface contacted & entered WALLRUN (normal=%s)" % str(wall_normal.snapped(Vector3(0.01, 0.01, 0.01))))
	else:
		_fail("Interaction WallRunPanelObstacle failed: normal=%s entered_wallrun=%s" % [str(wall_normal), str(entered_wallrun)])


func _interact_mechanical_door(scene: Node) -> void:
	var nodes := get_nodes_in_group("obstacle_mechanical_door")
	if nodes.is_empty():
		return
	var door := nodes[0] as MechanicalDoorObstacle
	var space := (scene as Node3D).get_world_3d().direct_space_state
	var saw_open_clear: bool = false
	var saw_closed_blocked: bool = false

	# Test at x = 0.8 (well within open_gap/2 = 3.7m when open, squarely on right blast leaf when closed)
	var ray_from: Vector3 = door.to_global(Vector3(0.8, 1.5, 3.0))
	var ray_to: Vector3 = door.to_global(Vector3(0.8, 1.5, -3.0))
	for _i in range(340):
		await physics_frame
		var hit: Dictionary = space.intersect_ray(PhysicsRayQueryParameters3D.create(ray_from, ray_to, 1))
		if door.is_open() and hit.is_empty():
			saw_open_clear = true
		elif (not door.is_open()) and (not hit.is_empty()):
			saw_closed_blocked = true
		if saw_open_clear and saw_closed_blocked:
			break

	if saw_open_clear and saw_closed_blocked:
		_pass("Interaction MechanicalDoorObstacle: verified open pass-through & closed solid block")
	else:
		_fail("Interaction MechanicalDoorObstacle failed: open_clear=%s closed_blocked=%s" % [str(saw_open_clear), str(saw_closed_blocked)])


func _interact_falling_structure(player: PlayerController) -> void:
	var nodes := get_nodes_in_group("obstacle_falling_structure")
	if nodes.is_empty():
		return
	var falling := nodes[0] as FallingStructureObstacle
	var hit_flag := [false]
	var cb := func(_actor: Node3D, _dmg: float) -> void: hit_flag[0] = true
	falling.actor_hit.connect(cb)

	_reset_player_hp(player)
	var hp_before: float = player.combat.hp if player.combat != null else 100.0
	for _i in range(320):
		player.global_position = falling.to_global(Vector3(0.0, 0.2, 0.0))
		player.velocity = Vector3.ZERO
		await physics_frame
		if hit_flag[0]:
			break

	falling.actor_hit.disconnect(cb)
	var hp_after: float = player.combat.hp if player.combat != null else 100.0
	if hit_flag[0]:
		_pass("Interaction FallingStructureObstacle: dropped truss damaged player (hp %.0f->%.0f)" % [hp_before, hp_after])
	else:
		_fail("Interaction FallingStructureObstacle: player was not hit during full drop cycle")


func _interact_multi_level_platform(player: PlayerController) -> void:
	var nodes := get_nodes_in_group("obstacle_multi_level_platform")
	if nodes.is_empty():
		return
	var plat := nodes[0] as MultiLevelPlatformObstacle
	_reset_player_hp(player)
	# Place player just above elevated catwalk deck and let physics settle
	player.global_position = plat.to_global(Vector3(0.0, plat.elevation + 0.35, 0.0))
	player.velocity = Vector3.ZERO
	await _step_physics(20)
	var local_y: float = plat.to_local(player.global_position).y
	var supported: bool = local_y >= plat.elevation - 0.25 and local_y <= plat.elevation + 0.6

	# Verify underpass beneath catwalk is unobstructed
	var space := player.get_world_3d().direct_space_state
	var u_from: Vector3 = plat.to_global(Vector3(0.0, 1.0, plat.deck_length * 0.4))
	var u_to: Vector3 = plat.to_global(Vector3(0.0, 1.0, -plat.deck_length * 0.4))
	var u_hit: Dictionary = space.intersect_ray(PhysicsRayQueryParameters3D.create(u_from, u_to, 1, [player.get_rid()]))
	var underpass_clear: bool = u_hit.is_empty()

	if supported and underpass_clear:
		_pass("Interaction MultiLevelPlatformObstacle: elevated deck supported player (local_y=%.2fm), underpass clear" % local_y)
	else:
		_fail("Interaction MultiLevelPlatformObstacle failed: supported=%s (local_y=%.2fm) underpass_clear=%s" % [
			str(supported), local_y, str(underpass_clear)
		])


func _test_ai_rivals(race_mgr: RaceManager, spline: TrackSpline, player: PlayerController) -> void:
	print("--- [3/3] AI Rivals Circuit Navigation Validation ---")
	if race_mgr == null or spline == null:
		_fail("RaceManager or TrackSpline missing")
		return
	if race_mgr.rivals.is_empty():
		_fail("No AI rivals spawned by RaceManager")
		return

	# Move player out of the way and ensure race is active
	var start_f: Dictionary = spline.sample_track(2.0)
	player.global_position = start_f["pos"] + Vector3(0.0, 0.35, 0.0)
	player.velocity = Vector3.ZERO
	if race_mgr.state == RaceManager.RaceState.COUNTDOWN:
		race_mgr._countdown_timer = 0.05
		await _step_physics(10)

	var loop_len: float = spline.loop_length
	var start_offsets: Dictionary = {}
	var prev_offsets: Dictionary = {}
	var total_progress: Dictionary = {}
	var mid_progress: Dictionary = {}

	for r: AIRivalController in race_mgr.rivals:
		var d0: float = spline.get_closest_offset(r.global_position)
		start_offsets[r.racer_name] = d0
		prev_offsets[r.racer_name] = d0
		total_progress[r.racer_name] = 0.0
		mid_progress[r.racer_name] = 0.0

	# Simulate 12 seconds (720 frames) of racing through obstacle sections
	var total_frames: int = 720
	var mid_frame: int = 480 # 8 seconds mark -> check last 4 seconds for stuckness
	for f_idx in range(total_frames):
		await physics_frame
		for r: AIRivalController in race_mgr.rivals:
			var cur_d: float = spline.get_closest_offset(r.global_position)
			var prev_d: float = float(prev_offsets[r.racer_name])
			var delta: float = cur_d - prev_d
			if delta < -loop_len * 0.5:
				delta += loop_len
			elif delta > loop_len * 0.5:
				delta -= loop_len
			total_progress[r.racer_name] = float(total_progress[r.racer_name]) + delta
			prev_offsets[r.racer_name] = cur_d
			if f_idx == mid_frame:
				mid_progress[r.racer_name] = float(total_progress[r.racer_name])

	var stuck_rivals: Array[String] = []
	var summary_parts: Array[String] = []
	for r: AIRivalController in race_mgr.rivals:
		var tot: float = float(total_progress[r.racer_name])
		var tail: float = tot - float(mid_progress[r.racer_name])
		summary_parts.append("%s:%.1fm(tail=%.1fm)" % [r.racer_name, tot, tail])
		if tot < 70.0 or tail < 10.0:
			stuck_rivals.append("%s(tot=%.1fm,tail=%.1fm)" % [r.racer_name, tot, tail])

	if stuck_rivals.is_empty():
		_pass("AI Rivals (%d) advanced smoothly through obstacle sections: %s" % [race_mgr.rivals.size(), ", ".join(summary_parts)])
	else:
		_fail("AI Rivals stuck or too slow: %s | All: %s" % [", ".join(stuck_rivals), ", ".join(summary_parts)])


func _run_capture_showcase() -> void:
	print("=== Cyber Rift Visual Showcase Capture START ===")
	var out_dir: String = "C:/Users/Surya/.gemini/antigravity/brain/5ebb5348-9e54-4e02-87b4-37af7ea37326"
	var args: PackedStringArray = OS.get_cmdline_user_args()
	for i in range(args.size() - 1):
		if args[i] == "--out-dir":
			out_dir = args[i + 1]

	var packed := load(SCENE_PATH) as PackedScene
	if packed == null:
		printerr("Failed to load " + SCENE_PATH)
		quit(1)
		return

	var scene := packed.instantiate()
	root.add_child(scene)
	current_scene = scene

	# Wait a few frames for scene, shaders, and rivals to initialize
	for _i in range(6):
		await process_frame

	var player := scene.get_node_or_null("Player") as PlayerController
	var spline := scene.get_node_or_null("TrackSpline") as TrackSpline
	var race_mgr := scene.get_node_or_null("RaceManager") as RaceManager
	if player == null or spline == null:
		printerr("Missing Player or TrackSpline for capture")
		quit(1)
		return

	if race_mgr != null and race_mgr.state == RaceManager.RaceState.COUNTDOWN:
		race_mgr._countdown_timer = 0.01

	player.set_controls_locked(true)
	var cam: CameraRig = player.camera_rig
	var L: float = spline.loop_length

	# 5 designed track showcase segments (start_t -> end_t, lane offset, filename, label)
	var segments: Array = [
		{"t0": 0.015, "t1": 0.068, "lane": -1.2, "file": "sec1_highspeed_straight.png", "label": "High-speed straight launch with rivals and cargo containers"},
		{"t0": 0.132, "t1": 0.175, "lane": 0.0, "file": "sec2_laser_corridor.png", "label": "Laser obstacle corridor with slide gates and blast doors"},
		{"t0": 0.288, "t1": 0.355, "lane": 0.5, "file": "sec3_jump_gap.png", "label": "Jump and gap sequence with electric floors and collapsing roads"},
		{"t0": 0.428, "t1": 0.485, "lane": 1.8, "file": "sec4_wallrun_section.png", "label": "Wall-running section with glowing holo-rail panels"},
		{"t0": 0.728, "t1": 0.798, "lane": 0.4, "file": "sec6_hazard_bridge.png", "label": "Narrow hazard bridge with crushing pistons and falling trusses"},
	]

	for seg: Dictionary in segments:
		var t0: float = float(seg["t0"])
		var t1: float = float(seg["t1"])
		var lane: float = float(seg["lane"])
		var frames_per_seg: int = 24
		var snap_frame: int = 12

		for f_idx in range(frames_per_seg):
			var u: float = float(f_idx) / float(frames_per_seg - 1)
			var dist: float = lerpf(t0, t1, u) * L
			var samp: Dictionary = spline.sample_track(dist)
			var fwd: Vector3 = samp["forward"]
			var right: Vector3 = samp["right"]
			var pos: Vector3 = samp["pos"] + right * lane + Vector3(0.0, 0.35, 0.0)

			player.global_position = pos
			player.velocity = fwd * 14.0
			var yaw: float = atan2(-fwd.x, -fwd.z)
			player._facing_yaw_rad = yaw
			player.visual_root.rotation.y = yaw

			# Smoothly snap camera at start of each showcase cut, then follow smoothly
			if f_idx == 0:
				cam._target_yaw_rad = yaw
				cam._current_yaw_rad = yaw
				cam._target_pitch_rad = deg_to_rad(-11.0)
				cam._current_pitch_rad = deg_to_rad(-11.0)
				cam._follow_xz = Vector2(pos.x, pos.z)
				cam._follow_y = pos.y
				cam.global_position = pos
				cam._apply_rig_transforms()
			else:
				cam._target_yaw_rad = yaw
				cam.update_camera(1.0 / 30.0, MovementStateMachine.State.RUN, fwd * 14.0, 0.0, false)

			await process_frame

			if f_idx == snap_frame:
				var img: Image = root.get_texture().get_image()
				if img != null:
					var save_path: String = out_dir.path_join(str(seg["file"]))
					var err: int = img.save_png(save_path)
					print("[CAPTURE] %s (err=%d) | %s" % [save_path, err, str(seg["label"])])

	print("=== Cyber Rift Visual Showcase Capture DONE ===")
	quit(0)


func _run_capture_controls() -> void:
	print("=== Cyber Rift Controls Screenshot Capture START ===")
	var out_path: String = "C:/Users/Surya/.gemini/antigravity/brain/5ebb5348-9e54-4e02-87b4-37af7ea37326/autorun_aesthetic_controls.png"
	var packed := load(SCENE_PATH) as PackedScene
	if packed == null:
		printerr("Failed to load " + SCENE_PATH)
		quit(1)
		return

	var scene := packed.instantiate()
	root.add_child(scene)
	current_scene = scene

	for _i in range(6):
		await process_frame

	var player := scene.get_node_or_null("Player") as PlayerController
	var spline := scene.get_node_or_null("TrackSpline") as TrackSpline
	var race_mgr := scene.get_node_or_null("RaceManager") as RaceManager
	if race_mgr != null and race_mgr.state == RaceManager.RaceState.COUNTDOWN:
		race_mgr._countdown_timer = 0.01

	# Let player auto-run forward naturally for ~35 frames so rivals, HUD, and new controls are live
	for _i in range(35):
		await process_frame

	var img: Image = root.get_texture().get_image()
	if img != null:
		var err: int = img.save_png(out_path)
		print("[CAPTURE] %s (err=%d)" % [out_path, err])
	print("=== Cyber Rift Controls Screenshot Capture DONE ===")
	quit(0)
