class_name MinimapControl
extends Control
## Top-Right 2D Circuit Loop Minimap matching Reference Image 2.
## Draws the closed Neon District highway loop, checkered start/finish flag, and live colour-coded racer dots.

var spline: TrackSpline = null
var race_manager: RaceManager = null


func _process(_dt: float) -> void:
	if visible:
		queue_redraw()


func _draw() -> void:
	var rect_sz: Vector2 = size
	if rect_sz.x < 10.0 or rect_sz.y < 10.0:
		return

	# Sleek dark translucent esports card background
	var bg_rect := Rect2(Vector2.ZERO, rect_sz)
	draw_rect(bg_rect, Color(0.04, 0.06, 0.14, 0.72), true)
	draw_rect(bg_rect, Color(0.25, 0.85, 1.0, 0.65), false, 1.8)

	if spline == null:
		return

	var norm_pts: PackedVector2Array = spline.get_minimap_polyline()
	if norm_pts.size() < 3:
		return

	var pad: float = 12.0
	var inner: Vector2 = rect_sz - Vector2(pad * 2.0, pad * 2.0)
	var scaled := PackedVector2Array()
	for uv: Vector2 in norm_pts:
		scaled.append(Vector2(pad + uv.x * inner.x, pad + uv.y * inner.y))

	# Outer light track outline + inner dark-slate asphalt ribbon
	draw_polyline(scaled, Color(0.86, 0.90, 0.98, 0.85), 8.5, true)
	draw_polyline(scaled, Color(0.22, 0.25, 0.36, 0.96), 5.2, true)

	# Checkered finish marker at start point
	var finish_pt: Vector2 = scaled[0]
	for gx in range(2):
		for gy in range(2):
			var c_col: Color = Color.WHITE if ((gx + gy) % 2 == 0) else Color(0.08, 0.08, 0.12)
			draw_rect(Rect2(finish_pt + Vector2((gx - 1) * 5.0, (gy - 1) * 5.0), Vector2(5.0, 5.0)), c_col, true)

	if race_manager == null:
		return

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

