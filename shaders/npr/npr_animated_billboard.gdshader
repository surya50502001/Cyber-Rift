shader_type spatial;
render_mode cull_disabled, unshaded;

// Animated holographic highway billboard shader with LED scanlines, neon border chaser, and subtle hologram pulse.

uniform sampler2D billboard_tex : source_color, filter_linear_mipmap;
uniform vec4 tint_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform vec4 border_neon : source_color = vec4(1.0, 0.24, 0.76, 1.0);
uniform float brightness : hint_range(0.5, 4.0) = 1.45;
uniform float use_texture : hint_range(0.0, 1.0) = 1.0;

void fragment() {
	vec2 uv = UV;
	// Occasional subtle holographic scan-wave
	float wave = sin(uv.y * 18.0 - TIME * 3.2) * 0.003;
	uv.x = clamp(uv.x + wave, 0.0, 1.0);

	vec3 tex_col = texture(billboard_tex, uv).rgb;
	// Procedural fallback gradient if texture not assigned
	vec3 fallback = mix(vec3(0.22, 0.08, 0.42), border_neon.rgb, smoothstep(0.2, 0.9, sin(uv.x * 8.0 + TIME * 2.0) * 0.5 + 0.5));
	vec3 col = mix(fallback, tex_col, use_texture) * tint_color.rgb;

	// Fine horizontal LED scanlines
	float scan = 0.88 + 0.12 * sin(UV.y * 140.0 - TIME * 8.0);
	col *= scan * brightness;

	// Animated neon border chaser frame
	float bx = min(UV.x, 1.0 - UV.x);
	float by = min(UV.y, 1.0 - UV.y);
	float border = 1.0 - smoothstep(0.015, 0.035, min(bx, by * 0.55));
	float chase = 0.65 + 0.35 * sin((UV.x + UV.y) * 16.0 - TIME * 6.0);
	col = mix(col, border_neon.rgb * 1.9 * chase, border);

	ALBEDO = col;
}

