shader_type spatial;
render_mode blend_add, cull_disabled, unshaded, depth_draw_never;

// Crackling electric-cyan plasma beam & energy blade shader with scrolling lightning core.

uniform vec4 core_color : source_color = vec4(0.88, 0.98, 1.0, 1.0);
uniform vec4 corona_color : source_color = vec4(0.08, 0.82, 1.0, 1.0);
uniform float scroll_speed : hint_range(1.0, 30.0) = 16.0;
uniform float energy_mult : hint_range(0.5, 6.0) = 2.6;

varying vec2 v_uv;

void vertex() {
	v_uv = UV;
	// Subtle high-frequency electric jitter along beam body
	float jitter = sin(UV.y * 28.0 - TIME * 38.0) * cos(UV.x * 14.0 + TIME * 24.0) * 0.035;
	VERTEX.x += jitter;
	VERTEX.y += jitter * 0.6;
}

void fragment() {
	float streak1 = sin(v_uv.y * 22.0 - TIME * scroll_speed) * 0.5 + 0.5;
	float streak2 = cos(v_uv.y * 41.0 - TIME * scroll_speed * 1.7 + v_uv.x * 9.0) * 0.5 + 0.5;
	float arc = smoothstep(0.55, 0.95, streak1 * 0.6 + streak2 * 0.55);

	float center_core = 1.0 - smoothstep(0.0, 0.42, abs(v_uv.x - 0.5));
	vec3 col = mix(corona_color.rgb, core_color.rgb, clamp(center_core * 0.75 + arc * 0.5, 0.0, 1.0));
	ALBEDO = col * energy_mult * (0.75 + 0.45 * arc);
	ALPHA = clamp(0.55 + arc * 0.45, 0.0, 1.0);
}

