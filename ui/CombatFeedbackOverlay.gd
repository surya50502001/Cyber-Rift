class_name CombatFeedbackOverlay
extends Control
## Screen-Space Battle Race Combat Feedback Overlay (Addition #5):
## 1. Rotating Red Target-Lock Reticle + brackets on the player's locked rival (Reference Image 2!)
## 2. Floating Rival Overhead Nameplates with Avatar Badge + Delayed Ghost Burn-Down HP Bars
## 3. World-to-screen animated Floating Damage & Power-Up Indicators

var player: PlayerController = null
var race_manager: RaceManager = null

var _reticle_angle: float = 0.0
var _popups: Array[Dictionary] = []
var _portraits_cache: Dictionary = {}


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	call_deferred("_connect_vfx_signals")


func _connect_vfx_signals() -> void:
	var vfx := get_tree().get_first_node_in_group("combat_vfx_manager") as CombatVFXManager
	if vfx != null and not vfx.damage_feedback_event.is_connected(_on_damage_feedback):
		vfx.damage_feedback_event.connect(_on_damage_feedback)


func _on_damage_feedback(world_pos: Vector3, text: String, col: Color, is_big: bool) -> void:
	_popups.append({
		"world_pos": world_pos,
		"text": text,
		"color": col,
		"is_big": is_big,
		"age": 0.0,
		"lifetime": 0.85 if not is_big else 1.15,
		"jitter_x": randf_range(-18.0, 18.0),
	})


func _process(dt: float) -> void:
	_reticle_angle = fposmod(_reticle_angle + dt * 2.8, TAU)
	for i in range(_popups.size() - 1, -1, -1):
		var p: Dictionary = _popups[i]
		p["age"] = float(p["age"]) + dt
		if float(p["age"]) >= float(p["lifetime"]):
			_popups.remove_at(i)
	queue_redraw()


func _draw() -> void:
	var cam: Camera3D = get_viewport().get_camera_3d()
	if cam == null:
		return

	_draw_rival_overhead_plates(cam)
	_draw_target_lock_reticle(cam)
	_draw_floating_damage_popups(cam)


func _draw_rival_overhead_plates(cam: Camera3D) -> void:
	if race_manager == null:
		return
	var font: Font = ThemeDB.fallback_font
	var locked: Node3D = player.combat.locked_target if (player != null and player.combat != null) else null

	for rival: AIRivalController in race_manager.rivals:
		if not is_instance_valid(rival) or not rival.is_inside_tree():
			continue
		var head_w: Vector3 = rival.get_head_nameplate_pos()
		if cam.is_position_behind(head_w):
			continue
		var dist: float = cam.global_position.distance_to(head_w)
		if dist > 52.0:
			continue

		var sp: Vector2 = cam.unproject_position(head_w) + Vector2(0.0, -14.0)
		var is_locked: bool = (rival == locked)
		var bar_w: float = 104.0 if is_locked else 88.0
		var bar_h: float = 8.0
		var tl := Vector2(sp.x - bar_w * 0.5, sp.y)

		# Circular portrait / colour badge on left of nameplate
		var badge_center := Vector2(tl.x - 14.0, tl.y + 1.0)
		var ring_col: Color = Color(1.0, 0.22, 0.28) if is_locked else rival.minimap_color
		draw_circle(badge_center, 13.5, Color(0.06, 0.08, 0.16, 0.92))
		var tex: Texture2D = _get_portrait(rival.portrait_path)
		if tex != null:
			draw_texture_rect(tex, Rect2(badge_center - Vector2(10, 10), Vector2(20, 20)), false)
		draw_arc(badge_center, 13.5, 0.0, TAU, 20, ring_col, 2.2, true)

		# Rival Name
		if font != null:
			draw_string_outline(font, Vector2(tl.x + 2.0, tl.y - 4.0), rival.racer_name, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, 4, Color(0.05, 0.05, 0.12, 0.95))
			draw_string(font, Vector2(tl.x + 2.0, tl.y - 4.0), rival.racer_name, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color.WHITE)

		# HP Bar with delayed Ghost Burn-Down Fill!
		var cc: CombatController = rival.combat
		var hp_frac: float = clampf(cc.hp / maxf(cc.max_hp, 1.0), 0.0, 1.0) if cc != null else 1.0
		var ghost_frac: float = clampf(cc.ghost_hp / maxf(cc.max_hp, 1.0), 0.0, 1.0) if cc != null else 1.0

		draw_rect(Rect2(tl, Vector2(bar_w, bar_h)), Color(0.06, 0.08, 0.14, 0.90), true)
		if ghost_frac > hp_frac:
			draw_rect(Rect2(tl, Vector2(bar_w * ghost_frac, bar_h)), Color(1.0, 0.88, 0.45, 0.95), true)
		var fill_col: Color = Color(1.0, 0.28, 0.28) if (is_locked or hp_frac < 0.4) else Color(0.18, 0.95, 0.48)
		draw_rect(Rect2(tl, Vector2(bar_w * hp_frac, bar_h)), fill_col, true)
		draw_rect(Rect2(tl, Vector2(bar_w, bar_h)), ring_col, false, 1.4)


func _draw_target_lock_reticle(cam: Camera3D) -> void:
	if player == null or player.combat == null:
		return
	var target: Node3D = player.combat.locked_target
	if target == null or not is_instance_valid(target):
		return
	var torso_w: Vector3 = target.call("get_torso_target_pos") if target.has_method("get_torso_target_pos") else (target.global_position + Vector3(0, 1.15, 0))
	if cam.is_position_behind(torso_w):
		return

	var center: Vector2 = cam.unproject_position(torso_w)
	var firing: bool = player.combat.is_firing_beam
	var radius: float = 34.0 if firing else 40.0
	var col: Color = Color(1.0, 0.18, 0.24, 0.95) if not firing else Color(1.0, 0.42, 0.22, 1.0)

	# 3 rotating segmented target-lock arcs (matching Reference Image 2 red target ring around Rival_07!)
	for i in range(3):
		var a0: float = _reticle_angle + float(i) * (TAU / 3.0)
		draw_arc(center, radius, a0, a0 + 1.35, 16, col, 3.0 if firing else 2.2, true)
	draw_arc(center, radius * 0.42, -_reticle_angle * 1.4, -_reticle_angle * 1.4 + 4.2, 14, Color(1.0, 0.78, 0.3, 0.85), 1.8, true)


func _draw_floating_damage_popups(cam: Camera3D) -> void:
	var font: Font = ThemeDB.fallback_font
	if font == null:
		return
	for p: Dictionary in _popups:
		var wpos: Vector3 = p["world_pos"]
		if cam.is_position_behind(wpos):
			continue
		var age: float = float(p["age"])
		var life: float = maxf(float(p["lifetime"]), 0.05)
		var t: float = clampf(age / life, 0.0, 1.0)
		var alpha: float = 1.0 - smoothstep(0.55, 1.0, t)

		var sp: Vector2 = cam.unproject_position(wpos) + Vector2(float(p["jitter_x"]), -age * 54.0)
		var fsize: int = 22 if bool(p["is_big"]) else 17
		var c: Color = p["color"]
		c.a = alpha
		draw_string_outline(font, sp, str(p["text"]), HORIZONTAL_ALIGNMENT_CENTER, -1, fsize, 5, Color(0.05, 0.04, 0.12, alpha * 0.95))
		draw_string(font, sp, str(p["text"]), HORIZONTAL_ALIGNMENT_CENTER, -1, fsize, c)


func _get_portrait(path: String) -> Texture2D:
	if path.is_empty():
		return null
	if _portraits_cache.has(path):
		return _portraits_cache[path]
	var tex: Texture2D = load(path) as Texture2D if ResourceLoader.exists(path) else null
	_portraits_cache[path] = tex
	return tex

