class_name CollapsingRoadObstacle
extends ObstacleBase
## Obstacle #3: Collapsing Neon Composite Deck Panel.
## - Cracked composite bridge panel with glowing fracture veins between intact support rails.
## - Stepping on or approaching triggers an amber fracture warning + shudder, then the deck
##   tilts and drops away into a jumpable gap before regenerating with a holographic shimmer.

@export var panel_width: float = 6.2
@export var panel_length: float = 6.5
@export var warning_duration: float = 0.72
@export var respawn_delay: float = 3.2
@export var drop_depth: float = 5.8

var _deck_body: StaticBody3D = null
var _deck_col: CollisionShape3D = null
var _deck_visual: Node3D = null
var _trigger_area: Area3D = null
var _vein_mat: ShaderMaterial = null
var _deck_mat: ShaderMaterial = null

var _state_timer: float = 0.0
var _drop_progress: float = 0.0


func configure(
	width: float = 6.2,
	length: float = 6.5,
	warn_sec: float = 0.72,
	respawn_sec: float = 3.2
) -> CollapsingRoadObstacle:
	panel_width = width
	panel_length = length
	warning_duration = maxf(warn_sec, 0.35)
	respawn_delay = maxf(respawn_sec, 1.2)
	return self


func _build_obstacle() -> void:
	obstacle_id = "collapsing_road"
	hazard_damage = 0.0
	add_to_group("obstacle_collapsing_road")

	var mat_rail := make_armor_mat(COLOR_ARMOR_DARK, Color(1.0, 0.62, 0.18), 0.65, 0.28, Color.BLACK, 0.0, 0.18)
	_deck_mat = make_armor_mat(Color(0.16, 0.20, 0.32), COLOR_SAFE, 0.55, 0.30, Color(0.06, 0.22, 0.28), 0.45, 0.22)
	_vein_mat = make_status_mat(COLOR_SAFE, 2.2)

	# Outer intact frame rails marking the gap edges clearly
	var frame_body := StaticBody3D.new()
	frame_body.name = "SupportRails"
	frame_body.collision_layer = 1
	frame_body.collision_mask = 0
	add_child(frame_body)

	for side_i in [-1.0, 1.0]:
		var rx: float = float(side_i) * (panel_width * 0.5 + 0.28)
		var rail_mi := MeshInstance3D.new()
		rail_mi.mesh = ProceduralMeshLib.create_chamfered_deck(0.45, 0.42, panel_length + 0.4, 0.12)
		rail_mi.material_override = mat_rail
		rail_mi.position = Vector3(rx, -0.18, 0.0)
		frame_body.add_child(rail_mi)

		var rail_col := CollisionShape3D.new()
		var r_box := BoxShape3D.new()
		r_box.size = Vector3(0.45, 0.42, panel_length + 0.4)
		rail_col.shape = r_box
		rail_col.position = Vector3(rx, -0.18, 0.0)
		frame_body.add_child(rail_col)

	# Collapsible deck body
	_deck_body = StaticBody3D.new()
	_deck_body.name = "CollapsibleDeck"
	_deck_body.collision_layer = 1
	_deck_body.collision_mask = 0
	add_child(_deck_body)

	_deck_col = CollisionShape3D.new()
	var d_box := BoxShape3D.new()
	d_box.size = Vector3(panel_width, 0.45, panel_length)
	_deck_col.shape = d_box
	_deck_col.position = Vector3(0.0, -0.225, 0.0)
	_deck_body.add_child(_deck_col)

	_deck_visual = Node3D.new()
	_deck_visual.name = "DeckVisual"
	add_child(_deck_visual)

	var slab := MeshInstance3D.new()
	slab.mesh = ProceduralMeshLib.create_chamfered_deck(panel_width, 0.44, panel_length, 0.18)
	slab.material_override = _deck_mat
	slab.position = Vector3(0.0, -0.22, 0.0)
	_deck_visual.add_child(slab)

	# Glowing diagonal fracture veins across the composite panel
	for f_idx in range(3):
		var vein := MeshInstance3D.new()
		vein.mesh = ProceduralMeshLib.create_chamfered_deck(panel_width * 0.88, 0.06, 0.14, 0.03)
		vein.material_override = _vein_mat
		var z_off: float = (float(f_idx) - 1.0) * (panel_length * 0.28)
		vein.position = Vector3(0.0, 0.02, z_off)
		vein.rotation.y = 0.28 if (f_idx % 2 == 0) else -0.32
		_deck_visual.add_child(vein)

	# Proximity & step-on trigger Area3D
	var trig_shape := BoxShape3D.new()
	trig_shape.size = Vector3(panel_width + 0.4, 2.2, panel_length + 1.8)
	_trigger_area = create_hazard_area("CollapseTriggerArea", trig_shape, Vector3(0.0, 1.0, 0.0))
	_trigger_area.body_entered.connect(_on_actor_triggered)
	add_child(_trigger_area)

	set_telegraph_state(TelegraphState.SAFE)


func trigger_collapse() -> void:
	if telegraph_state != TelegraphState.SAFE:
		return
	set_telegraph_state(TelegraphState.WARNING)
	_state_timer = warning_duration


func _on_actor_triggered(body: Node) -> void:
	if (body is CharacterBody3D) or body.is_in_group("combat_racer"):
		trigger_collapse()


func _physics_process(dt: float) -> void:
	match telegraph_state:
		TelegraphState.SAFE:
			_deck_visual.position = Vector3.ZERO
			_deck_visual.rotation = Vector3.ZERO
			_deck_visual.scale = Vector3.ONE
			_deck_col.disabled = false
			update_status_mat(_vein_mat, COLOR_SAFE, 1.8)
		TelegraphState.WARNING:
			_state_timer -= dt
			var t_prog: float = 1.0 - clampf(_state_timer / maxf(warning_duration, 0.05), 0.0, 1.0)
			var freq: float = 34.0 + t_prog * 28.0
			_deck_visual.position = Vector3(sin(Time.get_ticks_msec() * 0.04) * 0.07, sin(Time.get_ticks_msec() * 0.055) * 0.05, 0.0)
			_deck_visual.rotation.z = sin(_state_timer * freq) * 0.045 * (0.4 + t_prog)
			var pulse: float = 2.0 + 2.2 * absf(sin(_state_timer * 24.0))
			update_status_mat(_vein_mat, COLOR_WARNING, pulse)
			if _state_timer <= 0.0:
				set_telegraph_state(TelegraphState.DANGER)
				_deck_col.disabled = true
				_state_timer = respawn_delay
				_drop_progress = 0.0
				play_mech_sfx()
				spawn_obstacle_vfx_burst(global_position, false)
		TelegraphState.DANGER:
			_state_timer -= dt
			_drop_progress = minf(1.0, _drop_progress + dt * 2.6)
			_deck_visual.position.y = -drop_depth * (_drop_progress * _drop_progress)
			_deck_visual.rotation.x = _drop_progress * 0.65
			update_status_mat(_vein_mat, COLOR_DANGER, 2.8 * (1.0 - _drop_progress * 0.7))
			if _state_timer <= 0.0:
				set_telegraph_state(TelegraphState.COOLDOWN)
				_state_timer = 0.65
		TelegraphState.COOLDOWN:
			_state_timer -= dt
			var reg_t: float = 1.0 - clampf(_state_timer / 0.65, 0.0, 1.0)
			var smooth: float = reg_t * reg_t * (3.0 - 2.0 * reg_t)
			_deck_visual.position = Vector3(0.0, lerpf(-drop_depth * 0.45, 0.0, smooth), 0.0)
			_deck_visual.rotation = Vector3(lerpf(0.3, 0.0, smooth), 0.0, 0.0)
			_deck_visual.scale = Vector3.ONE * lerpf(0.85, 1.0, smooth)
			update_status_mat(_vein_mat, COLOR_COOLDOWN, 2.2)
			if _state_timer <= 0.0:
				_deck_col.disabled = false
				set_telegraph_state(TelegraphState.SAFE)
