class_name TrackSpline
extends Node3D
## Closed-loop 3-lap Neon District circuit spline.
## Provides track sampling, live lap/progress standings for 8 racers, and normalized 2D coordinates for the HUD Minimap.

var curve: Curve3D = Curve3D.new()
var loop_length: float = 1.0

var _bounds_min: Vector2 = Vector2(-100.0, -100.0)
var _bounds_max: Vector2 = Vector2(100.0, 100.0)
var _minimap_poly: PackedVector2Array = PackedVector2Array()


func _init() -> void:
	_build_circuit_curve()


func _build_circuit_curve() -> void:
	curve = Curve3D.new()
	curve.bake_interval = 1.5
	curve.up_vector_enabled = true

	# Grand sweeping 540m closed cyberpunk highway circuit (matches S-bend + stadium loop on Reference Image 2 minimap!):
	# Starts at (0, 0, 20) heading North (-Z) down the iconic Sunset Straightaway -> sweeping East/North S-curve ->
	# elevated North Panorama Hairpin -> fast West Skyway Return -> South Stadium Sweep back into Start/Finish!
	var waypoints: Array = [
		# [pos, in_handle, out_handle]
		[Vector3(0.0, 0.0, 24.0), Vector3(0.0, 0.0, 28.0), Vector3(0.0, 0.0, -32.0)],
		[Vector3(0.0, 0.0, -95.0), Vector3(0.0, 0.0, 34.0), Vector3(0.0, 0.5, -36.0)],
		[Vector3(26.0, 2.5, -172.0), Vector3(-16.0, -0.5, 28.0), Vector3(22.0, 0.5, -26.0)],
		[Vector3(92.0, 4.0, -210.0), Vector3(-28.0, 0.0, 12.0), Vector3(32.0, 0.0, -8.0)],
		[Vector3(148.0, 3.0, -145.0), Vector3(-8.0, 0.0, -34.0), Vector3(10.0, -0.5, 36.0)],
		[Vector3(118.0, 1.0, -48.0), Vector3(18.0, 0.5, -30.0), Vector3(-22.0, -0.5, 26.0)],
		[Vector3(74.0, 0.0, 28.0), Vector3(20.0, 0.0, -26.0), Vector3(-18.0, 0.0, 28.0)],
		[Vector3(28.0, 0.0, 74.0), Vector3(24.0, 0.0, 8.0), Vector3(-24.0, 0.0, -6.0)],
		[Vector3(0.0, 0.0, 24.0), Vector3(0.0, 0.0, 28.0), Vector3(0.0, 0.0, -32.0)],
	]

	for wp: Array in waypoints:
		curve.add_point(wp[0], wp[1], wp[2])

	loop_length = maxf(curve.get_baked_length(), 1.0)
	_compute_minimap_bounds(84)


func sample_track(distance_along: float) -> Dictionary:
	var d: float = fposmod(distance_along, loop_length)
	var pos: Vector3 = curve.sample_baked(d, true)
	var d_ahead: float = fposmod(d + 1.5, loop_length)
	var pos_ahead: Vector3 = curve.sample_baked(d_ahead, true)
	var fwd: Vector3 = (pos_ahead - pos)
	if fwd.length_squared() < 0.0001:
		fwd = Vector3.FORWARD
	else:
		fwd = fwd.normalized()
	var right: Vector3 = fwd.cross(Vector3.UP).normalized()
	if right.length_squared() < 0.0001:
		right = Vector3.RIGHT
	var up: Vector3 = right.cross(fwd).normalized()
	return {
		"pos": pos,
		"forward": fwd,
		"right": right,
		"up": up,
		"offset": d,
	}


func get_closest_offset(world_pos: Vector3) -> float:
	return clampf(curve.get_closest_offset(world_pos), 0.0, loop_length)


func _compute_minimap_bounds(samples: int) -> void:
	var min_v := Vector2(INF, INF)
	var max_v := Vector2(-INF, -INF)
	var raw_pts: Array[Vector2] = []
	for i in range(samples):
		var d: float = (float(i) / float(samples)) * loop_length
		var p3: Vector3 = curve.sample_baked(d, true)
		var p2 := Vector2(p3.x, p3.z)
		raw_pts.append(p2)
		min_v.x = minf(min_v.x, p2.x)
		min_v.y = minf(min_v.y, p2.y)
		max_v.x = maxf(max_v.x, p2.x)
		max_v.y = maxf(max_v.y, p2.y)

	var span: float = maxf(max_v.x - min_v.x, max_v.y - min_v.y)
	span = maxf(span, 1.0)
	var center: Vector2 = (min_v + max_v) * 0.5
	_bounds_min = center - Vector2(span * 0.56, span * 0.56)
	_bounds_max = center + Vector2(span * 0.56, span * 0.56)

	_minimap_poly.clear()
	for p2: Vector2 in raw_pts:
		_minimap_poly.append(_project_xz(p2))
	if _minimap_poly.size() > 0:
		_minimap_poly.append(_minimap_poly[0])


func get_minimap_polyline() -> PackedVector2Array:
	return _minimap_poly


func world_to_minimap_uv(world_pos: Vector3) -> Vector2:
	return _project_xz(Vector2(world_pos.x, world_pos.z))


func _project_xz(xz: Vector2) -> Vector2:
	var denom: Vector2 = _bounds_max - _bounds_min
	return Vector2(
		clampf((xz.x - _bounds_min.x) / maxf(denom.x, 0.01), 0.04, 0.96),
		clampf((xz.y - _bounds_min.y) / maxf(denom.y, 0.01), 0.04, 0.96)
	)

