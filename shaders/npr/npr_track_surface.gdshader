shader_type spatial;
render_mode cull_back, depth_draw_opaque;

// Stylized NPR cyber-highway surface shader with crisp lane markings, animated directional chevrons,
// warm-cool specular sheen, and readable Subway-Surfers-inspired high-speed lane contrast.

uniform vec4 road_color : source_color = vec4(0.14, 0.17, 0.30, 1.0);
uniform vec4 lane_stripe_color : source_color = vec4(0.22, 0.92, 1.0, 1.0);
uniform vec4 accent_color : source_color = vec4(1.0, 0.28, 0.72, 1.0);
uniform float lane_width : hint_range(2.0, 8.0) = 4.2;
uniform float chevron_speed : hint_range(0.0, 12.0) = 4.5;
uniform float roughness_val : hint_range(0.1, 0.9) = 0.38;

varying vec3 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	// Subtle composite tile pattern
	vec2 tile = fract(world_pos.xz * 0.25);
	float seam = max(smoothstep(0.96, 0.99, tile.x), smoothstep(0.96, 0.99, tile.y));
	vec3 col = mix(road_color.rgb, road_color.rgb * 0.78, seam * 0.45);

	// Crisp dashed lane dividers along Z
	float lane_x = abs(fract((world_pos.x + lane_width * 0.5) / lane_width) - 0.5);
	float dash = step(0.32, fract(world_pos.z * 0.18));
	float lane_line = (1.0 - smoothstep(0.015, 0.032, lane_x)) * dash;

	// Subtle animated forward chevron pulse down the center of each lane
	float sub_x = abs(fract(world_pos.x / lane_width) - 0.5) * 2.0;
	float chev_z = fract((world_pos.z * 0.14) + sub_x * 0.35 + TIME * chevron_speed * 0.14);
	float chevron = step(0.86, chev_z) * step(sub_x, 0.55) * 0.45;

	// Edge highlight near outer borders
	float edge_glow = smoothstep(5.5, 6.8, abs(world_pos.x)) * 0.35;

	ALBEDO = mix(col, lane_stripe_color.rgb, lane_line * 0.85);
	ROUGHNESS = roughness_val;
	METALLIC = 0.25;
	EMISSION = lane_stripe_color.rgb * (lane_line * 0.85 + chevron * 0.55) + accent_color.rgb * edge_glow;
}

void light() {
	float ndotl = dot(NORMAL, LIGHT);
	float band = smoothstep(-0.05, 0.12, ndotl);
	float lit = mix(0.45, 1.05, band);
	DIFFUSE_LIGHT += ALBEDO * LIGHT_COLOR * ATTENUATION * lit * 0.88;

	vec3 half_vec = normalize(LIGHT + VIEW);
	float spec = smoothstep(0.86, 0.94, max(dot(NORMAL, half_vec), 0.0));
	SPECULAR_LIGHT += LIGHT_COLOR * ATTENUATION * spec * 0.32;
}

