class_name MinimapControl
extends Control
## Top-Right 2D Circuit Loop Minimap matching Reference Image 2.
## Draws the closed Neon District highway loop, checkered start/finish flag, and live colour-coded racer dots.

var spline: TrackSpline = null:
	set(value):
		spline = value
		_static_dirty = true
		if _static_layer != null:
			_static_layer.queue_redraw()
var race_manager: RaceManager = null

var _static_layer: Control = null
var _static_dirty: bool = true
var _last_size: Vector2 = Vector2.ZERO
var _redraw_accum: float = 0.0
var _needs_initial_draw: bool = true
const REDRAW_INTERVAL: float = 0.05  # 20 Hz racer dot refresh


func _ready() -> void:
	_static_layer = Control.new()
	_static_layer.name = "StaticTrackLayer"
	_static_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_static_layer.show_behind_parent = true
	_static_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_static_layer.draw.connect(_draw_static_track)
	add_child(_static_layer)
	resized.connect(_on_resized)


func _on_resized() -> void:
	_static_dirty = true
	if _static_layer != null:
		_static_layer.queue_redraw()
	queue_redraw()


func _process(dt: float) -> void:
	if not visible:
		return
	if _static_dirty or size != _last_size:
		_last_size = size
		_static_dirty = false
		if _static_layer != null:
			_static_layer.queue_redraw()
	_redraw_accum += dt
	if _needs_initial_draw or _redraw_accum >= REDRAW_INTERVAL:
		_needs_initial_draw = false
		_redraw_accum = 0.0
		queue_redraw()


func _draw_static_track() -> void:
	if _static_layer == null:
		return
	var rect_sz: Vector2 = size
	if rect_sz.x < 10.0 or rect_sz.y < 10.0:
		return

	# Sleek dark translucent esports card background
	var bg_rect := Rect2(Vector2.ZERO, rect_sz)
	_static_layer.draw_rect(bg_rect, Color(0.04, 0.06, 0.14, 0.72), true)
	_static_layer.draw_rect(bg_rect, Color(0.25, 0.85, 1.0, 0.65), false, 1.8)

	if spline == null:
		return

	var norm_pts: PackedVector2Array = spline.get_minimap_polyline()
	if norm_pts.size() < 3:
		return

	var pad: float = 12.0
	var inner: Vector2 = rect_sz - Vector2(pad * 2.0, pad * 2.0)
	var scaled := PackedVector2Array()
	scaled.resize(norm_pts.size())
	for idx in range(norm_pts.size()):
		var uv: Vector2 = norm_pts[idx]
		scaled[idx] = Vector2(pad + uv.x * inner.x, pad + uv.y * inner.y)

	# Outer light track outline + inner dark-slate asphalt ribbon (drawn once on resize/init)
	_static_layer.draw_polyline(scaled, Color(0.86, 0.90, 0.98, 0.85), 8.5, true)
	_static_layer.draw_polyline(scaled, Color(0.22, 0.25, 0.36, 0.96), 5.2, true)

	# Checkered finish marker at start point
	var finish_pt: Vector2 = scaled[0]
	for gx in range(2):
		for gy in range(2):
			var c_col: Color = Color.WHITE if ((gx + gy) % 2 == 0) else Color(0.08, 0.08, 0.12)
			_static_layer.draw_rect(Rect2(finish_pt + Vector2((gx - 1) * 5.0, (gy - 1) * 5.0), Vector2(5.0, 5.0)), c_col, true)


func _draw() -> void:
	var rect_sz: Vector2 = size
	if rect_sz.x < 10.0 or rect_sz.y < 10.0 or spline == null or race_manager == null:
		return

	var pad: float = 12.0
	var inner: Vector2 = rect_sz - Vector2(pad * 2.0, pad * 2.0)

	# Draw AI rival dots first, then Player dot on top
	var player_pt := Vector2(-999.0, -999.0)
	for entry: Dictionary in race_manager.standings:
		var node := entry.get("node") as Node3D
		if node == null or not is_instance_valid(node):
			continue
		var uv: Vector2 = spline.world_to_minimap_uv(node.global_position)
		var pt := Vector2(pad + uv.x * inner.x, pad + uv.y * inner.y)
		if bool(entry.get("is_player", false)):
			player_pt = pt
		else:
			var r_col: Color = entry.get("color", Color(1.0, 0.36, 0.72))
			draw_circle(pt, 4.8, Color(0.05, 0.05, 0.1, 0.95))
			draw_circle(pt, 3.6, r_col)

	if player_pt.x > -100.0:
		draw_circle(player_pt, 6.8, Color.WHITE)
		draw_circle(player_pt, 5.0, Color(0.12, 0.94, 1.0, 1.0))

