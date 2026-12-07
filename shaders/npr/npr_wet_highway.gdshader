shader_type spatial;
render_mode cull_back, depth_draw_opaque;

// Rich, high-contrast glossy dark-slate cyberpunk highway shader (tuned via empirical GLES3/ANGLE capture).
// Deep midnight-slate wet composite deck with crisp metallic lane grooves, controlled neon edge reflections,
// subtle sunset center sheen, and saturated magenta/cyan directional road chevrons.

uniform vec4 asphalt_dark : source_color = vec4(0.035, 0.042, 0.085, 1.0);
uniform vec4 asphalt_mid : source_color = vec4(0.068, 0.078, 0.145, 1.0);
uniform vec4 sunset_reflect_color : source_color = vec4(1.0, 0.48, 0.24, 1.0);
uniform vec4 left_rail_neon : source_color = vec4(1.0, 0.56, 0.12, 1.0);
uniform vec4 right_rail_neon : source_color = vec4(1.0, 0.18, 0.68, 1.0);
uniform vec4 chevron_cyan : source_color = vec4(0.08, 0.90, 1.0, 1.0);
uniform vec4 chevron_pink : source_color = vec4(1.0, 0.20, 0.72, 1.0);
uniform float track_half_width : hint_range(4.0, 16.0) = 8.25;
uniform float chevron_speed : hint_range(0.0, 12.0) = 3.8;

void fragment() {
	float lateral = clamp(UV.x * 2.0 - 1.0, -1.0, 1.0);
	float along = UV.y;

	// Subtle brushed composite micro-grain & clean expansion seams (no wide stripe banding)
	float micro = sin(lateral * 140.0) * 0.5 + 0.5;
	float panel_seam_z = smoothstep(0.975, 0.996, fract(along * 0.10));
	float groove_center = 1.0 - smoothstep(0.005, 0.015, abs(lateral));
	float groove_lanes = 1.0 - smoothstep(0.005, 0.015, abs(abs(lateral) - 0.36));

	vec3 base = mix(asphalt_dark.rgb, asphalt_mid.rgb, micro * 0.25);
	base = mix(base, vec3(0.015, 0.02, 0.045), max(panel_seam_z, max(groove_center, groove_lanes)));

	// Crisp glowing dashed lane dividers
	float lane_dash = step(0.35, fract(along * 0.14));
	float lane_glow_mask = (1.0 - smoothstep(0.004, 0.013, abs(abs(lateral) - 0.36))) * lane_dash;

	// Saturated magenta/cyan directional road chevrons
	float lane_cell = fract((lateral + 1.0) * 1.5) * 2.0 - 1.0;
	float chev_scroll = fract(along * 0.065 - TIME * chevron_speed * 0.10 + abs(lane_cell) * 0.32);
	float chev_mask = smoothstep(0.87, 0.90, chev_scroll) * (1.0 - smoothstep(0.94, 0.97, chev_scroll));
	chev_mask *= step(abs(lane_cell), 0.52);
	vec3 chev_col = mix(chevron_pink.rgb, chevron_cyan.rgb, step(0.0, lateral));

	// Controlled wet-asphalt Fresnel edge reflections (concentrated near rails & grazing angles)
	float ndotv = clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	float fresnel = pow(1.0 - ndotv, 3.8);

	float left_bleed = pow(smoothstep(0.32, 1.0, -lateral), 2.2);
	float right_bleed = pow(smoothstep(0.32, 1.0, lateral), 2.2);
	float center_sunset = exp(-lateral * lateral * 7.5);

	vec3 env_refl = left_rail_neon.rgb * left_bleed * 0.42
		+ right_rail_neon.rgb * right_bleed * 0.46
		+ sunset_reflect_color.rgb * center_sunset * 0.18;
	env_refl *= (0.18 + fresnel * 0.72);

	ALBEDO = base;
	METALLIC = 0.48;
	ROUGHNESS = 0.20;
	EMISSION = env_refl + chevron_cyan.rgb * (lane_glow_mask * 0.42) + chev_col * (chev_mask * 0.85);
}

void light() {
	float ndotl = max(dot(NORMAL, LIGHT), 0.0);
	DIFFUSE_LIGHT += ALBEDO * LIGHT_COLOR * ATTENUATION * (0.35 + ndotl * 0.65);

	vec3 half_vec = normalize(LIGHT + VIEW);
	float ndoth = max(dot(NORMAL, half_vec), 0.0);
	float spec = pow(ndoth, 42.0) * 0.38;
	SPECULAR_LIGHT += LIGHT_COLOR * ATTENUATION * spec;
}
