shader_type spatial;
render_mode blend_mix, cull_disabled, unshaded, depth_draw_never;

// Animated NPR hologram shader for checkpoints, speed pads, laser gates, and finish portals.

uniform vec4 holo_color : source_color = vec4(0.12, 0.95, 1.0, 1.0);
uniform float alpha_base : hint_range(0.05, 1.0) = 0.48;
uniform float scanline_density : hint_range(4.0, 80.0) = 26.0;
uniform float scroll_speed : hint_range(-8.0, 8.0) = 2.5;
uniform float emission_boost : hint_range(0.5, 6.0) = 2.2;

varying vec3 local_pos;

void vertex() {
	local_pos = VERTEX;
}

void fragment() {
	float scan = 0.65 + 0.35 * sin((local_pos.y * scanline_density) - TIME * scroll_speed * 5.0);
	float fresnel = pow(1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0), 2.0);
	float pulse = 0.85 + 0.15 * sin(TIME * 4.0);
	ALBEDO = holo_color.rgb * emission_boost * pulse;
	ALPHA = clamp((alpha_base * scan) + fresnel * 0.45, 0.0, 0.92);
}

