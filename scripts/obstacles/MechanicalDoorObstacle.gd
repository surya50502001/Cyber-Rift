class_name MechanicalDoorObstacle
extends ObstacleBase
## Obstacle #8: Twin Heavy Armored Sliding Blast Doors.
## - Sculpted bulkhead buttresses, overhead lintel, and twin chamfered armored door leaves.
## - High-visibility Green (OPEN) -> Amber (CLOSING WARNING) -> Red (CLOSED) status light strips.
## - Smoothly cycles open/warning/closed windows with pinch hazard feedback if caught between leaves.

@export var corridor_width: float = 15.0
@export var door_height: float = 4.6
@export var max_open_gap: float = 7.4
@export var cycle_duration: float = 4.8
@export var phase_offset: float = 0.0

var _left_door: AnimatableBody3D = null
var _right_door: AnimatableBody3D = null
var _pinch_area: Area3D = null
var _status_mat: ShaderMaterial = null
var _time_accum: float = 0.0
var _leaf_width: float = 4.0
var _closed_x: float = 2.0
var _open_x: float = 5.5
var _slammed_this_cycle: bool = false


func configure(
	width: float = 15.0,
	height: float = 4.6,
	open_gap: float = 7.4,
	cycle_sec: float = 4.8,
	phase: float = 0.0
) -> MechanicalDoorObstacle:
	corridor_width = maxf(width, 6.0)
	door_height = maxf(height, 3.0)
	max_open_gap = clampf(open_gap, 3.2, corridor_width - 2.0)
	cycle_duration = maxf(cycle_sec, 2.2)
	phase_offset = phase
	return self


func _build_obstacle() -> void:
	obstacle_id = "mechanical_door"
	hazard_damage = 20.0
	add_to_group("obstacle_mechanical_door")
	_time_accum = phase_offset

	var mat_frame := make_armor_mat(COLOR_ARMOR_DARK, Color(0.24, 0.86, 1.0), 0.72, 0.28, Color.BLACK, 0.0, 0.22)
	var mat_leaf := make_armor_mat(COLOR_ARMOR_MID, Color(1.0, 0.56, 0.20), 0.70, 0.24, Color.BLACK, 0.0, 0.24)
	_status_mat = make_status_mat(COLOR_SAFE, 2.6)

	var half_w: float = corridor_width * 0.5
	_leaf_width = half_w - 0.65
	_closed_x = _leaf_width * 0.5 + 0.08
	_open_x = max_open_gap * 0.5 + _leaf_width * 0.5

	# Static bulkhead side jambs & overhead lintel
	var bulkhead := StaticBody3D.new()
	bulkhead.name = "BulkheadFrame"
	bulkhead.collision_layer = 1
	bulkhead.collision_mask = 0
	add_child(bulkhead)

	var jamb_mesh := ProceduralMeshLib.create_hex_pylon(0.75, door_height + 0.9)
	for side_i in [-1.0, 1.0]:
		var jx: float = float(side_i) * (half_w + 0.35)
		var j_mi := MeshInstance3D.new()
		j_mi.mesh = jamb_mesh
		j_mi.material_override = mat_frame
		j_mi.position = Vector3(jx, 0.0, 0.0)
		bulkhead.add_child(j_mi)

		var j_col := CollisionShape3D.new()
		var j_box := BoxShape3D.new()
		j_box.size = Vector3(1.3, door_height + 0.9, 1.4)
		j_col.shape = j_box
		j_col.position = Vector3(jx, (door_height + 0.9) * 0.5, 0.0)
		bulkhead.add_child(j_col)

	var lintel_mi := MeshInstance3D.new()
	lintel_mi.mesh = ProceduralMeshLib.create_chamfered_deck(corridor_width + 2.0, 1.05, 1.65, 0.25)
	lintel_mi.material_override = mat_frame
	lintel_mi.position = Vector3(0.0, door_height + 0.52, 0.0)
	bulkhead.add_child(lintel_mi)

	# Overhead status light bar (visible from far down the corridor)
	for z_side in [-1.0, 1.0]:
		var light_bar := MeshInstance3D.new()
		light_bar.mesh = ProceduralMeshLib.create_chamfered_deck(corridor_width * 0.72, 0.32, 0.16, 0.05)
		light_bar.material_override = _status_mat
		light_bar.position = Vector3(0.0, door_height + 0.52, float(z_side) * 0.85)
		bulkhead.add_child(light_bar)

	# Twin sliding armored door leaves
	_left_door = _create_door_leaf("LeftBlastDoor", -1.0, mat_leaf)
	_right_door = _create_door_leaf("RightBlastDoor", 1.0, mat_leaf)
	_left_door.position = Vector3(-_open_x, 0.0, 0.0)
	_right_door.position = Vector3(_open_x, 0.0, 0.0)
	add_child(_left_door)
	add_child(_right_door)

	# Center pinch Area3D active only during closing/closed seam
	var pinch_shape := BoxShape3D.new()
	pinch_shape.size = Vector3(1.4, door_height - 0.3, 1.1)
	_pinch_area = create_hazard_area("DoorPinchArea", pinch_shape, Vector3(0.0, door_height * 0.5, 0.0))
	_pinch_area.body_entered.connect(_on_pinch_body_entered)
	add_child(_pinch_area)

	set_telegraph_state(TelegraphState.SAFE)


func _create_door_leaf(leaf_name: String, side_sign: float, mat_leaf: ShaderMaterial) -> AnimatableBody3D:
	var leaf := AnimatableBody3D.new()
	leaf.name = leaf_name
	leaf.collision_layer = 1
	leaf.collision_mask = 0
	leaf.sync_to_physics = false

	var panel_mi := MeshInstance3D.new()
	panel_mi.mesh = ProceduralMeshLib.create_chamfered_deck(_leaf_width, door_height, 0.95, 0.20)
	panel_mi.material_override = mat_leaf
	panel_mi.position = Vector3(0.0, door_height * 0.5, 0.0)
	leaf.add_child(panel_mi)

	# Vertical status light strip along inner leading edge
	var edge_x: float = -side_sign * (_leaf_width * 0.5 - 0.14)
	var strip := MeshInstance3D.new()
	strip.mesh = ProceduralMeshLib.create_chamfered_deck(0.22, door_height - 0.4, 1.04, 0.05)
	strip.material_override = _status_mat
	strip.position = Vector3(edge_x, door_height * 0.5, 0.0)
	leaf.add_child(strip)

	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(_leaf_width, door_height, 0.95)
	col.shape = box
	col.position = Vector3(0.0, door_height * 0.5, 0.0)
	leaf.add_child(col)
	return leaf


func is_open() -> bool:
	return telegraph_state == TelegraphState.SAFE or telegraph_state == TelegraphState.WARNING


func _physics_process(dt: float) -> void:
	_time_accum += dt
	var phase: float = fposmod(_time_accum, cycle_duration) / cycle_duration
	var door_x: float = _open_x

	if phase < 0.46:
		# OPEN (Green)
		_slammed_this_cycle = false
		set_telegraph_state(TelegraphState.SAFE)
		door_x = _open_x
		update_status_mat(_status_mat, COLOR_SAFE, 2.5)
	elif phase < 0.64:
		# WARNING (Flashing Amber + shudder)
		set_telegraph_state(TelegraphState.WARNING)
		var w_t: float = (phase - 0.46) / 0.18
		var shudder: float = sin(_time_accum * 46.0) * 0.06
		door_x = lerpf(_open_x, _open_x - 0.45, w_t) + shudder
		var flash: float = 1.6 + 2.2 * absf(sin(_time_accum * 22.0))
		update_status_mat(_status_mat, COLOR_WARNING, flash)
	elif phase < 0.86:
		# CLOSED / SLAMMING (Red)
		set_telegraph_state(TelegraphState.DANGER)
		var close_t: float = clampf((phase - 0.64) / 0.09, 0.0, 1.0)
		door_x = lerpf(_open_x - 0.45, _closed_x, close_t * close_t)
		update_status_mat(_status_mat, COLOR_DANGER, 3.0)
		if close_t >= 0.98 and not _slammed_this_cycle:
			_slammed_this_cycle = true
			play_mech_sfx()
		if close_t > 0.35:
			_check_pinch_overlaps()
	else:
		# OPENING (Cooldown)
		set_telegraph_state(TelegraphState.COOLDOWN)
		var open_t: float = (phase - 0.86) / 0.14
		var smooth: float = open_t * open_t * (3.0 - 2.0 * open_t)
		door_x = lerpf(_closed_x, _open_x, smooth)
		update_status_mat(_status_mat, COLOR_WARNING, 1.8)

	_left_door.position.x = -door_x
	_right_door.position.x = door_x


func _check_pinch_overlaps() -> void:
	if _pinch_area == null:
		return
	for b in _pinch_area.get_overlapping_bodies():
		_pinch_actor(b)


func _on_pinch_body_entered(body: Node) -> void:
	if telegraph_state == TelegraphState.DANGER:
		_pinch_actor(body)


func _pinch_actor(body: Node) -> void:
	if not (body is Node3D):
		return
	var actor := body as Node3D
	var push: Vector3 = global_basis.z * 9.0 + Vector3.UP * 2.6
	apply_hazard_to_actor(actor, hazard_damage, push, 0.32, actor.global_position + Vector3(0.0, 1.1, 0.0))
