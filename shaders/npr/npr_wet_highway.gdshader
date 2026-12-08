shader_type spatial;
render_mode cull_back, depth_draw_opaque;

// Zone-aware weathered cyberpunk highway shader (GL Compatibility safe).
// Varies organically across Zone A (0.00-0.34 Industrial City), Zone B (0.34-0.67 Scrap District),
// and Zone C (0.67-1.00 Battle District) with asphalt grain, chipped cracks, tar-seamed patches,
// tire skid marks, glossy oil stains, exposed riveted steel plates, and roughness-modulated specular.

uniform vec4 asphalt_dark : source_color = vec4(0.035, 0.042, 0.085, 1.0);
uniform vec4 asphalt_mid : source_color = vec4(0.068, 0.078, 0.145, 1.0);
uniform vec4 sunset_reflect_color : source_color = vec4(1.0, 0.48, 0.24, 1.0);
uniform vec4 left_rail_neon : source_color = vec4(1.0, 0.56, 0.12, 1.0);
uniform vec4 right_rail_neon : source_color = vec4(1.0, 0.18, 0.68, 1.0);
uniform vec4 chevron_cyan : source_color = vec4(0.08, 0.90, 1.0, 1.0);
uniform vec4 chevron_pink : source_color = vec4(1.0, 0.20, 0.72, 1.0);
uniform float track_half_width : hint_range(4.0, 16.0) = 8.25;
uniform float chevron_speed : hint_range(0.0, 12.0) = 3.8;
uniform float loop_length : hint_range(100.0, 5000.0) = 900.0;

varying float spec_mask;
varying float spec_power;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

void fragment() {
	float lateral = clamp(UV.x * 2.0 - 1.0, -1.0, 1.0);
	float along = UV.y;
	float frac = clamp(along / max(loop_length, 1.0), 0.0, 1.0);

	// Smooth zone weights: Zone A (0.00..0.34), Zone B (0.34..0.67), Zone C (0.67..1.00)
	float w_b = smoothstep(0.30, 0.38, frac) * (1.0 - smoothstep(0.63, 0.71, frac));
	float w_c = smoothstep(0.63, 0.71, frac) * (1.0 - smoothstep(0.96, 1.00, frac));
	float w_showcase = smoothstep(0.41, 0.43, frac) * (1.0 - smoothstep(0.55, 0.57, frac));
	float w_damage = clamp(w_b * 0.65 + w_c * 1.0 + w_showcase * 0.32, 0.0, 1.0);

	// Multi-scale procedural coordinates (3 shared vnoise calls for fast iGPU/WebGL fillrate)
	vec2 road_uv = vec2(lateral * track_half_width, along);
	float n_fine = vnoise(road_uv * 4.5);
	float n_macro = vnoise(vec2(lateral * 2.2, along * 0.08));
	float n_med = vnoise(road_uv * 0.50 + vec2(n_macro * 1.8, n_fine * 0.6));
	float grain = n_fine * 0.70 + n_macro * 0.30;
	float macro_var = n_macro;

	// Expansion seams & lane grooves
	float panel_seam_z = smoothstep(0.978, 0.996, fract(along * 0.10));
	float groove_center = 1.0 - smoothstep(0.005, 0.015, abs(lateral));
	float groove_lanes = 1.0 - smoothstep(0.005, 0.015, abs(abs(lateral) - 0.36));

	vec3 base = mix(asphalt_dark.rgb, asphalt_mid.rgb, grain * (0.38 + 0.24 * w_showcase) + macro_var * 0.18);
	// Stronger gritty aggregate & dusty/neglected 2040-2070 tone in Scrap Showcase (0.42..0.56)
	base = mix(base, vec3(0.085, 0.075, 0.070) * (0.75 + 0.5 * n_fine), w_showcase * 0.38);

	// Repaired asphalt / concrete patches with dark tar seam & chipped bevel
	vec2 patch_grid = vec2(lateral * 2.6, along * 0.14);
	vec2 patch_id = floor(patch_grid);
	vec2 patch_f = fract(patch_grid);
	float patch_rnd = hash21(patch_id);
	float patch_edge = min(min(patch_f.x, 1.0 - patch_f.x), min(patch_f.y, 1.0 - patch_f.y));
	float patch_thresh = mix(0.86, 0.56, w_damage);
	float patch_active = step(patch_thresh, patch_rnd);
	float patch_shape = smoothstep(0.08, 0.14, patch_edge) * patch_active;
	float tar_seam = (smoothstep(0.04, 0.08, patch_edge) - smoothstep(0.08, 0.13, patch_edge)) * patch_active;
	float bevel_hi = (smoothstep(0.12, 0.15, patch_edge) - smoothstep(0.15, 0.19, patch_edge)) * patch_active;

	vec3 patch_col = mix(vec3(0.022, 0.025, 0.046), vec3(0.13, 0.135, 0.175), step(0.86, patch_rnd));
	base = mix(base, patch_col, patch_shape * 0.84);
	base = mix(base, vec3(0.010, 0.011, 0.018), tar_seam * 0.92);
	base += vec3(0.045, 0.048, 0.065) * bevel_hi;

	// Exposed riveted metallic road plates (0.22-0.28 brushed/rusted steel + dark recessed border + clear rivets)
	float plate_thresh = mix(0.965, 0.83, w_damage);
	float plate_active = step(plate_thresh, patch_rnd);
	float is_plate = smoothstep(0.10, 0.14, patch_edge) * plate_active;
	float plate_border = (smoothstep(0.05, 0.10, patch_edge) - smoothstep(0.10, 0.15, patch_edge)) * plate_active;
	vec2 rivet_uv = abs(patch_f - 0.5);
	float rivet_dist = length(rivet_uv - vec2(0.35));
	float rivet_rim = (1.0 - smoothstep(0.045, 0.065, rivet_dist)) * step(0.28, rivet_uv.x) * step(0.28, rivet_uv.y);
	float rivet_cap = (1.0 - smoothstep(0.022, 0.042, rivet_dist)) * step(0.28, rivet_uv.x) * step(0.28, rivet_uv.y);
	vec3 plate_col = mix(vec3(0.22, 0.25, 0.30), vec3(0.28, 0.21, 0.16), w_b * 0.65) * (0.86 + 0.28 * grain);
	plate_col = mix(plate_col, vec3(0.03, 0.032, 0.045), plate_border);
	plate_col = mix(plate_col, vec3(0.06, 0.065, 0.08), rivet_rim);
	plate_col += vec3(0.24, 0.26, 0.30) * rivet_cap;
	base = mix(base, plate_col, is_plate);

	// Irregular cracks + secondary branching cracks in showcase, with lighter chipped-asphalt edge highlight
	float crack_dist = min(abs(n_med - 0.5), mix(1.0, abs(n_fine - 0.5) * 1.35, w_showcase));
	float crack_region = smoothstep(0.32, 0.70, n_macro) * (0.28 + 0.72 * w_damage) * (1.0 - is_plate);
	float crack_line = (1.0 - smoothstep(0.0, 0.028 + w_c * 0.016, crack_dist)) * crack_region;
	float crack_chip = (smoothstep(0.020, 0.036, crack_dist) - smoothstep(0.036, 0.062, crack_dist)) * crack_region;
	base = mix(base, vec3(0.115, 0.125, 0.170), crack_chip * 0.55);
	base = mix(base, vec3(0.008, 0.010, 0.018), crack_line * 0.92);

	// Dual-lane tire skid marks (higher contrast in Zone B/C)
	float tire_l = exp(-pow((abs(lateral) - 0.18) * 14.0, 2.0));
	float tire_r = exp(-pow((abs(lateral) - 0.54) * 14.0, 2.0));
	float tire_wear = (tire_l + tire_r) * (0.45 + 0.55 * n_macro);
	base = mix(base, vec3(0.012, 0.014, 0.024), tire_wear * (0.42 + 0.28 * w_damage));

	// Glossy oil stains, scorch marks (Zone C), and outer shoulder grime/rust
	float oil_n = smoothstep(0.64, 0.84, n_med) * (1.0 - is_plate);
	float oil_mask = oil_n * (0.35 + 0.55 * w_damage);
	base = mix(base, vec3(0.010, 0.012, 0.022), oil_mask * 0.85);

	float scorch = smoothstep(0.60, 0.82, n_macro) * w_c * (1.0 - is_plate);
	base = mix(base, vec3(0.016, 0.013, 0.018), scorch * 0.75);

	float edge_wear = smoothstep(mix(0.74, 0.62, w_showcase), 0.98, abs(lateral) + (grain - 0.5) * 0.18);
	vec3 grime_col = mix(vec3(0.12, 0.085, 0.06), vec3(0.20, 0.125, 0.072), clamp(w_b + w_showcase * 0.35, 0.0, 1.0));
	base = mix(base, grime_col, edge_wear * (0.24 + 0.52 * w_damage));

	// Darken seams and grooves
	base = mix(base, vec3(0.012, 0.015, 0.032), max(panel_seam_z, max(groove_center, groove_lanes)));

	// Crisp glowing dashed lane dividers & directional chevrons (muted/scuffed in 0.42..0.56 showcase)
	float lane_dash = step(0.35, fract(along * 0.14));
	float showcase_scuff = mix(1.0, 0.28 + 0.52 * n_fine, w_showcase);
	float lane_wear = clamp(1.0 - crack_line * 0.55 - scorch * 0.40, 0.48, 1.0) * showcase_scuff;
	float lane_glow_mask = (1.0 - smoothstep(0.004, 0.013, abs(abs(lateral) - 0.36))) * lane_dash * lane_wear;

	float lane_cell = fract((lateral + 1.0) * 1.5) * 2.0 - 1.0;
	float chev_scroll = fract(along * 0.065 - TIME * chevron_speed * 0.10 + abs(lane_cell) * 0.32);
	float chev_mask = smoothstep(0.87, 0.90, chev_scroll) * (1.0 - smoothstep(0.94, 0.97, chev_scroll));
	chev_mask *= step(abs(lane_cell), 0.52) * lane_wear;
	vec3 chev_col = mix(chevron_pink.rgb, chevron_cyan.rgb, step(0.0, lateral));

	// Surface-type specular & Fresnel modulation (dry asphalt/cracks/scorch = 0.12, oil = 0.55, steel plate = 0.65)
	float dry_factor = clamp(scorch + crack_line + edge_wear * 0.6 + w_damage * 0.35, 0.0, 1.0);
	float base_spec = mix(0.24, 0.12, dry_factor);
	spec_mask = mix(base_spec, 0.55, clamp(oil_mask * 1.35, 0.0, 1.0));
	spec_mask = mix(spec_mask, 0.65, is_plate);
	spec_power = mix(24.0, 56.0, clamp(oil_mask * 1.35, 0.0, 1.0));
	spec_power = mix(spec_power, 48.0, is_plate);

	float ndotv = clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	float fresnel = pow(1.0 - ndotv, 4.2);
	float refl_atten = clamp(0.45 - dry_factor * 0.32 + oil_mask * 0.45 + is_plate * 0.35, 0.10, 0.85);

	float left_bleed = pow(smoothstep(0.32, 1.0, -lateral), 2.2);
	float right_bleed = pow(smoothstep(0.32, 1.0, lateral), 2.2);
	float center_sunset = exp(-lateral * lateral * 7.5);

	vec3 env_refl = left_rail_neon.rgb * left_bleed * 0.36
		+ right_rail_neon.rgb * right_bleed * 0.40
		+ sunset_reflect_color.rgb * center_sunset * 0.14;
	env_refl *= (0.10 + fresnel * 0.62) * refl_atten * mix(1.0, 0.42, w_showcase);

	ALBEDO = base;
	METALLIC = mix(0.24, 0.78, is_plate);
	ROUGHNESS = clamp(mix(0.46, 0.72, dry_factor) - oil_mask * 0.34 - is_plate * 0.24, 0.18, 0.78);
	EMISSION = env_refl + chevron_cyan.rgb * (lane_glow_mask * 0.46) + chev_col * (chev_mask * 0.84 * mix(1.0, 0.48, w_showcase));
}

void light() {
	float ndotl = max(dot(NORMAL, LIGHT), 0.0);
	DIFFUSE_LIGHT += ALBEDO * LIGHT_COLOR * ATTENUATION * (0.35 + ndotl * 0.65);

	vec3 half_vec = normalize(LIGHT + VIEW);
	float ndoth = max(dot(NORMAL, half_vec), 0.0);
	float spec = pow(ndoth, spec_power) * spec_mask;
	SPECULAR_LIGHT += LIGHT_COLOR * ATTENUATION * spec;
}
