shader_type spatial;
render_mode cull_back, depth_draw_opaque;

// Stylized NPR architectural shader for cyberpunk towers, walls, and sculpted arena facades.
// Generates beveled structural panels, lit multi-story windows, height colour gradient, and cel lighting.

uniform vec4 base_color : source_color = vec4(0.16, 0.20, 0.36, 1.0);
uniform vec4 top_color : source_color = vec4(0.28, 0.24, 0.52, 1.0);
uniform vec4 shadow_tint : source_color = vec4(0.12, 0.09, 0.28, 1.0);
uniform vec4 window_color_a : source_color = vec4(0.15, 0.94, 1.0, 1.0);
uniform vec4 window_color_b : source_color = vec4(1.0, 0.34, 0.72, 1.0);
uniform vec4 sunset_rim_color : source_color = vec4(1.0, 0.56, 0.36, 1.0);
uniform float window_density : hint_range(0.0, 1.0) = 0.36;
uniform float window_emission : hint_range(0.0, 5.0) = 1.25;
uniform float height_grad_max : hint_range(4.0, 80.0) = 36.0;
uniform float panel_size : hint_range(1.0, 12.0) = 4.0;
uniform float enable_windows : hint_range(0.0, 1.0) = 1.0;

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
	// Vertical stylized gradient so skyline feels sunlit and colourful rather than muddy
	float h_t = clamp((world_pos.y + 4.0) / height_grad_max, 0.0, 1.0);
	vec3 wall_col = mix(base_color.rgb, top_color.rgb, h_t);

	// Triplanar architectural panel seams
	vec2 uv_side = abs(world_normal.x) > 0.5 ? world_pos.zy : world_pos.xy;
	vec2 panel_uv = fract(uv_side / panel_size);
	float seam = step(0.95, panel_uv.x) + step(0.95, panel_uv.y);
	wall_col = mix(wall_col, wall_col * 0.68, clamp(seam, 0.0, 1.0) * 0.55);

	// Stylized glowing cyberpunk windows on vertical walls only
	float is_wall = 1.0 - smoothstep(0.45, 0.65, abs(world_normal.y));
	vec2 win_grid = vec2(uv_side.x * 0.45, uv_side.y * 0.32);
	vec2 cell_id = floor(win_grid);
	vec2 cell_uv = fract(win_grid);
	float in_win = step(0.16, cell_uv.x) * step(cell_uv.x, 0.84) * step(0.24, cell_uv.y) * step(cell_uv.y, 0.78);
	float rnd = hash21(cell_id);
	float lit_mask = step(1.0 - window_density, rnd) * in_win * is_wall * enable_windows;
	// Keep ground floor clean (above y = 2.0)
	lit_mask *= smoothstep(1.5, 2.5, world_pos.y);

	vec3 win_col = mix(window_color_a.rgb, window_color_b.rgb, step(0.62, hash21(cell_id + 19.3)));

	ALBEDO = mix(wall_col, win_col, lit_mask * 0.35);
	ROUGHNESS = mix(0.55, 0.18, lit_mask);
	METALLIC = 0.22;

	float fresnel = pow(1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0), 3.4);
	EMISSION = win_col * lit_mask * window_emission + mix(top_color.rgb, sunset_rim_color.rgb, h_t) * fresnel * 0.22;
}

void light() {
	float ndotl = dot(NORMAL, LIGHT);
	float band1 = smoothstep(-0.1, 0.04, ndotl);
	float band2 = smoothstep(0.45, 0.58, ndotl);
	float lit = mix(0.38, 0.80, band1);
	lit = mix(lit, 1.10, band2);
	vec3 tint = mix(shadow_tint.rgb, vec3(1.0), band1);
	DIFFUSE_LIGHT += ALBEDO * tint * LIGHT_COLOR * ATTENUATION * lit * 0.85;
}

