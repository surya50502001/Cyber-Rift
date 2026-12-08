shader_type spatial;
render_mode cull_back, depth_draw_opaque;

// Stylized NPR architectural shader for cyberpunk towers, walls, and sculpted arena facades.
// Generates beveled structural panels, lit multi-story windows, height colour gradient, and cel lighting.

uniform vec4 base_color : source_color = vec4(0.16, 0.20, 0.36, 1.0);
uniform vec4 top_color : source_color = vec4(0.28, 0.24, 0.52, 1.0);
uniform vec4 shadow_tint : source_color = vec4(0.32, 0.28, 0.44, 1.0);
uniform vec4 window_color_a : source_color = vec4(0.15, 0.94, 1.0, 1.0);
uniform vec4 window_color_b : source_color = vec4(1.0, 0.34, 0.72, 1.0);
uniform vec4 sunset_rim_color : source_color = vec4(1.0, 0.56, 0.36, 1.0);
uniform float window_density : hint_range(0.0, 1.0) = 0.36;
uniform float window_emission : hint_range(0.0, 5.0) = 1.25;
uniform float height_grad_max : hint_range(4.0, 260.0) = 48.0;
uniform float height_grad_min : hint_range(-40.0, 20.0) = -18.0;
uniform float panel_size : hint_range(1.0, 16.0) = 4.0;
uniform float enable_windows : hint_range(0.0, 1.0) = 1.0;
uniform float window_min_y : hint_range(-30.0, 20.0) = -14.0;
uniform float weathering_strength : hint_range(0.0, 1.0) = 0.42;
uniform float metallic_amount : hint_range(0.0, 1.0) = 0.24;
uniform float rim_strength : hint_range(0.0, 1.0) = 0.28;
uniform float flicker_speed : hint_range(0.0, 10.0) = 0.0;

varying vec3 world_pos;
varying vec3 world_normal;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	// Vertical stylized gradient from grounded base (-18m) up to skyline crowns
	float h_t = clamp((world_pos.y - height_grad_min) / max(height_grad_max - height_grad_min, 1.0), 0.0, 1.0);
	vec3 wall_col = mix(base_color.rgb, top_color.rgb, h_t);

	// Triplanar architectural panel seams & weathered concrete/metal variation
	vec2 uv_side = abs(world_normal.x) > 0.5 ? world_pos.zy : (abs(world_normal.z) > 0.5 ? world_pos.xy : world_pos.xz);
	vec2 panel_id = floor(uv_side / panel_size);
	vec2 panel_uv = fract(uv_side / panel_size);
	float panel_rnd = hash21(panel_id);
	float seam = step(0.95, panel_uv.x) + step(0.95, panel_uv.y);
	float streak = hash21(vec2(floor(uv_side.x * 1.4), floor(uv_side.y * 0.08)));
	float grime = mix(1.0, 0.72 + 0.28 * panel_rnd, weathering_strength) * mix(1.0, 0.78 + 0.22 * streak, weathering_strength);
	float base_grime = mix(0.62, 1.0, smoothstep(-20.0, -8.0, world_pos.y));
	wall_col *= grime * base_grime;
	wall_col = mix(wall_col, wall_col * 0.58, clamp(seam, 0.0, 1.0) * 0.65);

	// Stylized glowing cyberpunk windows on vertical walls only (with room-cluster grouping)
	float is_wall = 1.0 - smoothstep(0.45, 0.65, abs(world_normal.y));
	vec2 win_grid = vec2(uv_side.x * 0.45, uv_side.y * 0.32);
	vec2 cell_id = floor(win_grid);
	vec2 cell_uv = fract(win_grid);
	float in_win = step(0.14, cell_uv.x) * step(cell_uv.x, 0.86) * step(0.22, cell_uv.y) * step(cell_uv.y, 0.80);
	float rnd = hash21(cell_id);
	// Cluster rooms horizontally so lit windows form realistic apartment/industrial bands
	float cluster_rnd = hash21(vec2(floor(cell_id.x * 0.35), cell_id.y));
	float combined_rnd = mix(rnd, cluster_rnd, 0.55);
	float lit_mask = step(1.0 - window_density, combined_rnd) * in_win * is_wall * enable_windows;
	lit_mask *= smoothstep(window_min_y - 0.5, window_min_y + 1.0, world_pos.y);
	if (flicker_speed > 0.01) {
		float flk = step(0.32, fract(sin(TIME * flicker_speed + rnd * 47.0) * 0.5 + 0.5));
		lit_mask *= mix(0.22, 1.0, flk);
	}

	vec3 win_col = mix(window_color_a.rgb, window_color_b.rgb, step(0.68, hash21(cell_id + 19.3)));

	ALBEDO = mix(wall_col, win_col, lit_mask * 0.42);
	ROUGHNESS = mix(0.88, 0.24, lit_mask);
	METALLIC = metallic_amount * (1.0 - 0.45 * weathering_strength);
	SPECULAR = 0.22;

	float fresnel = pow(1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0), 3.6);
	float matte_rim = rim_strength * (1.0 - 0.55 * weathering_strength);
	EMISSION = win_col * lit_mask * window_emission + mix(top_color.rgb, sunset_rim_color.rgb, h_t) * fresnel * matte_rim;
}

void light() {
	float ndotl = dot(NORMAL, LIGHT);
	float band1 = smoothstep(-0.1, 0.04, ndotl);
	float band2 = smoothstep(0.45, 0.58, ndotl);
	float lit = mix(0.50, 0.84, band1);
	lit = mix(lit, 1.10, band2);
	vec3 tint = mix(shadow_tint.rgb, vec3(1.0), band1);
	DIFFUSE_LIGHT += ALBEDO * tint * LIGHT_COLOR * ATTENUATION * lit * 0.85;
}

